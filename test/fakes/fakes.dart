// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:dualcheevos/src/appearance_service.dart';
import 'package:dualcheevos/src/device_stats_service.dart';
import 'package:dualcheevos/src/display_service.dart';
import 'package:dualcheevos/src/emulator_service.dart';
import 'package:dualcheevos/src/models.dart';
import 'package:dualcheevos/src/ra_client.dart';
import 'package:dualcheevos/src/settings_store.dart';
import 'package:dualcheevos/src/update_service.dart';
import 'package:flutter/services.dart';

/// In-memory settings. Stands in for SharedPreferencesAsync.
class FakeSettingsStore implements SettingsStore {
  FakeSettingsStore([this.settings = const AppSettings()]);

  AppSettings settings;
  int saves = 0;

  @override
  Future<AppSettings> load() async => settings;

  @override
  Future<void> save(AppSettings s) async {
    settings = s;
    saves++;
  }

  /// Picked achievement sets by game id.
  final achievementSets = <int, int>{};

  @override
  Future<int?> loadAchievementSet(int gameId) async => achievementSets[gameId];

  @override
  Future<void> saveAchievementSet(int gameId, int? setId) async {
    if (setId == null || setId == gameId) {
      achievementSets.remove(gameId);
    } else {
      achievementSets[gameId] = setId;
    }
  }

  PinnedGame? pinnedGame;

  @override
  Future<PinnedGame?> loadPinnedGame() async => pinnedGame;

  @override
  Future<void> savePinnedGame(PinnedGame? pin) async => pinnedGame = pin;

  bool headerCollapsed = false;

  @override
  Future<bool> loadHeaderCollapsed() async => headerCollapsed;

  @override
  Future<void> saveHeaderCollapsed(bool collapsed) async => headerCollapsed = collapsed;
}

/// Scripted RetroAchievements API.
class FakeRaClient implements RaClient {
  UserPresence presence = const UserPresence(user: 'Player', lastGameId: null, richPresence: '');
  GameProgress? game;

  /// When set, every call throws it.
  RaApiException? failure;

  final calls = <String>[];

  @override
  Future<UserPresence> getPresence({required String username, required String apiKey}) async {
    calls.add('presence:$username');
    if (failure != null) throw failure!;
    return presence;
  }

  @override
  Future<GameProgress> getGameProgress(
    int gameId, {
    required String username,
    required String apiKey,
  }) async {
    calls.add('game:$gameId');
    if (failure != null) throw failure!;
    return gamesById[gameId] ?? game!;
  }

  List<RecentGame> recentGames = const [];

  @override
  Future<List<RecentGame>> getRecentlyPlayedGames({
    required String username,
    required String apiKey,
    int count = 50,
  }) async {
    calls.add('recent:$username');
    if (failure != null) throw failure!;
    return recentGames;
  }

  /// Games by id for [getGameProgress]; falls back to [game].
  final gamesById = <int, GameProgress>{};

  /// Game lists by system id for [getSystemGames].
  final systemGames = <int, List<SystemGame>>{};

  @override
  Future<List<SystemGame>> getSystemGames(int consoleId, {required String apiKey}) async {
    calls.add('system:$consoleId');
    if (failure != null) throw failure!;
    return systemGames[consoleId] ?? const [];
  }

  List<RaConsole> consoles = const [];

  @override
  Future<List<RaConsole>> getConsoles({required String apiKey}) async {
    calls.add('consoles');
    if (failure != null) throw failure!;
    return consoles;
  }

  @override
  void close() {}
}

/// Scripted usage access and open emulator.
class FakeEmulatorService implements EmulatorService {
  bool access = false;
  String? emulator;
  int settingsOpened = 0;

  @override
  Future<bool> hasAccess() async => access;

  @override
  Future<void> openAccessSettings() async => settingsOpened++;

  @override
  Future<String?> openEmulator() async => access ? emulator : null;
}

class FakeDisplayService implements DisplayService {
  FakeDisplayService({this.displays = const [], this.launchError});

  final List<DisplayInfo> displays;
  final PlatformException? launchError;
  final launched = <int>[];

  @override
  Future<List<DisplayInfo>> listDisplays() async => displays;

  @override
  Future<int?> currentDisplayId() async => displays.isEmpty ? null : displays.first.id;

  /// When set, the companion "lands" on this display instead of the requested one.
  int? landsOn;

  @override
  Future<int?> launchCompanion(int displayId) async {
    if (launchError != null) throw launchError!;
    launched.add(displayId);
    setCompanionOpen(true);
    return landsOn ?? displayId;
  }

  bool companionOpen = false;
  void Function(bool open)? _onCompanion;

  /// Simulates the companion opening or closing on its own (e.g. from the other screen).
  void setCompanionOpen(bool open) {
    companionOpen = open;
    _onCompanion?.call(open);
  }

  @override
  Future<void> closeCompanion() async => setCompanionOpen(false);

  @override
  Future<bool> isCompanionOpen() async => companionOpen;

  @override
  void listenCompanion(void Function(bool open) onChanged) => _onCompanion = onChanged;
}

/// Returns whatever [stats] holds.
class FakeDeviceStatsService implements DeviceStatsService {
  DeviceStats? stats = const DeviceStats(
    batteryLevel: 85,
    cpuTempC: 52,
    cpuFreqMhz: 2400,
    gpuFreqMhz: 680,
    gpuBusy: 45,
    ramUsedMb: 5120,
    ramTotalMb: 12288,
    batteryTempC: 34,
  );
  int reads = 0;

  @override
  Future<DeviceStats?> read() async {
    reads++;
    return stats;
  }
}

/// Records what would be applied instead of touching GetX's app state.
class FakeAppearanceService implements AppearanceService {
  final applied = <AppSettings>[];

  @override
  Future<void> apply(AppSettings s) async => applied.add(s);
}

Achievement achievement(
  int id, {
  bool unlocked = false,
  bool hardcore = false,
  AchievementType type = AchievementType.normal,
}) {
  final date = DateTime.utc(2026, 1, 1);
  return Achievement(
    id: id,
    title: 'Achievement $id',
    description: 'Do thing $id',
    points: 5,
    badgeName: '0000$id',
    displayOrder: id,
    type: type,
    earnedAt: unlocked ? date : null,
    earnedHardcoreAt: unlocked && hardcore ? date : null,
  );
}

GameProgress gameWith(
  List<Achievement> achievements, {
  int id = 1,
  String title = 'Test Game',
  int consoleId = 0,
}) => GameProgress(
      id: id,
      title: title,
      consoleName: 'Test Console',
      imageIcon: '',
      achievements: achievements,
      consoleId: consoleId,
    );

/// Update checks without GitHub or the package installer.
class FakeUpdateService implements UpdateService {
  FakeUpdateService({this.update, this.failInstall = false});

  /// What the next check finds (null: up to date).
  AppUpdate? update;
  bool failInstall;
  final installed = <AppUpdate>[];
  int checks = 0;

  @override
  Future<String> currentVersion() async => '0.1.0';

  @override
  Future<AppUpdate?> checkForUpdate() async {
    checks++;
    return update;
  }

  @override
  Future<void> downloadAndInstall(AppUpdate update) async {
    if (failInstall) throw PlatformException(code: 'download_failed');
    installed.add(update);
  }
}
