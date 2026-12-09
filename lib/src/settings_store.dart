// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  const AppSettings({
    this.username = '',
    this.apiKey = '',
    this.hardcore = false,
    this.pollSeconds = 30,
    this.companionDisplayId,
  });

  final String username;
  final String apiKey;

  /// Count only hardcore unlocks.
  final bool hardcore;

  /// How often the companion asks RetroAchievements for updates.
  final int pollSeconds;

  /// Display the user picked for the companion, if any.
  final int? companionDisplayId;

  bool get hasCredentials => username.trim().isNotEmpty && apiKey.trim().isNotEmpty;

  AppSettings copyWith({
    String? username,
    String? apiKey,
    bool? hardcore,
    int? pollSeconds,
    int? companionDisplayId,
  }) =>
      AppSettings(
        username: username ?? this.username,
        apiKey: apiKey ?? this.apiKey,
        hardcore: hardcore ?? this.hardcore,
        pollSeconds: pollSeconds ?? this.pollSeconds,
        companionDisplayId: companionDisplayId ?? this.companionDisplayId,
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
    );
  }

  Future<void> save(AppSettings s) async {
    await _prefs.setString(_kUser, s.username.trim());
    await _prefs.setString(_kKey, s.apiKey.trim());
    await _prefs.setBool(_kHardcore, s.hardcore);
    await _prefs.setInt(_kPoll, s.pollSeconds);
    final display = s.companionDisplayId;
    if (display == null) {
      await _prefs.remove(_kDisplay);
    } else {
      await _prefs.setInt(_kDisplay, display);
    }
  }
}
