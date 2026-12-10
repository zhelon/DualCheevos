// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:flutter/material.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// UI language. [system] follows the device (Spanish if the device is in
/// Spanish, English otherwise).
enum AppLanguage { system, en, es }

class AppSettings {
  const AppSettings({
    this.username = '',
    this.apiKey = '',
    this.hardcore = false,
    this.pollSeconds = 30,
    this.companionDisplayId,
    this.themeMode = ThemeMode.system,
    this.language = AppLanguage.system,
    this.showDeviceStats = true,
  });

  final String username;
  final String apiKey;

  /// Count only hardcore unlocks.
  final bool hardcore;

  /// How often the companion asks RetroAchievements for updates.
  final int pollSeconds;

  /// Display the user picked for the companion, if any.
  final int? companionDisplayId;

  /// Light, dark or follow the system. Applies to both screens.
  final ThemeMode themeMode;

  /// Applies to both screens.
  final AppLanguage language;

  /// Status bar on the companion (battery, temperature, CPU, GPU, RAM, clock).
  final bool showDeviceStats;

  bool get hasCredentials => username.trim().isNotEmpty && apiKey.trim().isNotEmpty;

  AppSettings copyWith({
    String? username,
    String? apiKey,
    bool? hardcore,
    int? pollSeconds,
    int? companionDisplayId,
    ThemeMode? themeMode,
    AppLanguage? language,
    bool? showDeviceStats,
  }) =>
      AppSettings(
        username: username ?? this.username,
        apiKey: apiKey ?? this.apiKey,
        hardcore: hardcore ?? this.hardcore,
        pollSeconds: pollSeconds ?? this.pollSeconds,
        companionDisplayId: companionDisplayId ?? this.companionDisplayId,
        themeMode: themeMode ?? this.themeMode,
        language: language ?? this.language,
        showDeviceStats: showDeviceStats ?? this.showDeviceStats,
      );
}

/// Settings are shared between the setup screen and the companion screen.
/// Each screen runs its own Flutter engine, so this uses [SharedPreferencesAsync],
/// which always reads from disk instead of a per-engine cache.
class SettingsStore {
  SettingsStore([SharedPreferencesAsync? prefs]) : _prefs = prefs ?? SharedPreferencesAsync();

  static const _kUser = 'ra_username';
  static const _kKey = 'ra_web_api_key';
  static const _kHardcore = 'hardcore';
  static const _kPoll = 'poll_seconds';
  static const _kDisplay = 'companion_display_id';
  static const _kTheme = 'theme_mode';
  static const _kLanguage = 'language';
  static const _kDeviceStats = 'show_device_stats';

  /// Never ask RA more often than this.
  static const int minPollSeconds = 30;

  final SharedPreferencesAsync _prefs;

  Future<AppSettings> load() async {
    final poll = await _prefs.getInt(_kPoll) ?? 30;
    return AppSettings(
      username: await _prefs.getString(_kUser) ?? '',
      apiKey: await _prefs.getString(_kKey) ?? '',
      hardcore: await _prefs.getBool(_kHardcore) ?? false,
      pollSeconds: poll < minPollSeconds ? minPollSeconds : poll,
      companionDisplayId: await _prefs.getInt(_kDisplay),
      themeMode: _byName(ThemeMode.values, await _prefs.getString(_kTheme), ThemeMode.system),
      language: _byName(AppLanguage.values, await _prefs.getString(_kLanguage), AppLanguage.system),
      showDeviceStats: await _prefs.getBool(_kDeviceStats) ?? true,
    );
  }

  /// Stored by name so reordering the enums never changes saved values.
  static T _byName<T extends Enum>(List<T> values, String? name, T fallback) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }

  static String _setKey(int gameId) => 'achievement_set_$gameId';

  /// The achievement set (a subset's game id) picked while playing [gameId],
  /// or null for the game's own set.
  Future<int?> loadAchievementSet(int gameId) => _prefs.getInt(_setKey(gameId));

  Future<void> saveAchievementSet(int gameId, int? setId) async {
    if (setId == null || setId == gameId) {
      await _prefs.remove(_setKey(gameId));
    } else {
      await _prefs.setInt(_setKey(gameId), setId);
    }
  }

  static const _kPinnedGame = 'pinned_game_id';
  static const _kPinnedAt = 'pinned_at_ms';

  /// The game picked by hand as the current one, if any.
  Future<PinnedGame?> loadPinnedGame() async {
    final id = await _prefs.getInt(_kPinnedGame);
    if (id == null || id <= 0) return null;
    final at = await _prefs.getInt(_kPinnedAt) ?? 0;
    return PinnedGame(
      gameId: id,
      pinnedAt: DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
    );
  }

  /// Null unpins: the companion follows RetroAchievements again.
  Future<void> savePinnedGame(PinnedGame? pin) async {
    if (pin == null) {
      await _prefs.remove(_kPinnedGame);
      await _prefs.remove(_kPinnedAt);
    } else {
      await _prefs.setInt(_kPinnedGame, pin.gameId);
      await _prefs.setInt(_kPinnedAt, pin.pinnedAt.millisecondsSinceEpoch);
    }
  }

  static const _kHeaderCollapsed = 'companion_header_collapsed';

  /// The companion's game header is shrunk to one row, leaving room for the list.
  Future<bool> loadHeaderCollapsed() async => await _prefs.getBool(_kHeaderCollapsed) ?? false;

  Future<void> saveHeaderCollapsed(bool collapsed) => _prefs.setBool(_kHeaderCollapsed, collapsed);

  Future<void> save(AppSettings s) async {
    await _prefs.setString(_kUser, s.username.trim());
    await _prefs.setString(_kKey, s.apiKey.trim());
    await _prefs.setBool(_kHardcore, s.hardcore);
    await _prefs.setInt(_kPoll, s.pollSeconds);
    await _prefs.setString(_kTheme, s.themeMode.name);
    await _prefs.setString(_kLanguage, s.language.name);
    await _prefs.setBool(_kDeviceStats, s.showDeviceStats);
    final display = s.companionDisplayId;
    if (display == null) {
      await _prefs.remove(_kDisplay);
    } else {
      await _prefs.setInt(_kDisplay, display);
    }
  }
}
