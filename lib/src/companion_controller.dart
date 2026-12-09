// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'appearance_service.dart';
import 'demo_data.dart';
import 'device_stats_service.dart';
import 'models.dart';
import 'ra_client.dart';
import 'settings_store.dart';
import 'translations.dart';

enum CompanionFilter { locked, unlocked, all }

/// What the companion shows: the game being played, the list of played games,
/// or one of those games.
enum CompanionPage { current, library, libraryGame }

/// State of the companion screen.
///
/// Every few seconds it asks RetroAchievements what the user is playing
/// (LastGameID + Rich Presence) and refreshes that game's achievement list.
/// New unlocks show up as a banner.
class CompanionController extends GetxController with WidgetsBindingObserver {
  CompanionController({
    required SettingsStore store,
    required RaClient client,
    required AppearanceService appearance,
    required DeviceStatsService deviceStats,
    DateTime Function()? clock,
  }) : _store = store,
       _client = client,
       _appearance = appearance,
       _deviceStats = deviceStats,
       _now = clock ?? DateTime.now;

  /// Current time; replaceable in tests.
  final DateTime Function() _now;

  /// How often to look for credentials while there are none
  /// (they may be saved on the other screen at any moment).
  static const int noCredentialsPollSeconds = 5;

  static const Duration bannerDuration = Duration(seconds: 8);

  /// How long into the demo the sample unlock happens.
  static const Duration demoUnlockDelay = Duration(seconds: 4);

  /// How often to check for theme/language changes made on the setup screen.
  /// Only reads the settings from disk; it never calls RetroAchievements.
  static const Duration appearanceCheckInterval = Duration(seconds: 3);

  final SettingsStore _store;
  final RaClient _client;
  final AppearanceService _appearance;
  final DeviceStatsService _deviceStats;

  /// How often to refresh the device status bar. Local only, no network.
  static const Duration deviceStatsInterval = Duration(seconds: 2);

  final settings = const AppSettings().obs;
  final loaded = false.obs;
  final presence = Rxn<UserPresence>();

  /// A game is running right now (the emulator pinged RA recently), or the demo
  /// is on. Otherwise the current page shows the last game played.
  bool get playingNow => demo.value || (presence.value?.isPlayingAt(_now()) ?? false);
  final game = Rxn<GameProgress>();
  final error = Rxn<TrText>();
  final filter = CompanionFilter.locked.obs;
  final banner = Rxn<Achievement>();

  final page = CompanionPage.current.obs;

  /// Played games, most recent first (the "My games" list).
  final recentGames = <RecentGame>[].obs;
  final libraryLoading = false.obs;
  final libraryError = Rxn<TrText>();

  /// A game picked from "My games", with the user's progress.
  final browsedGame = Rxn<GameProgress>();
  final browsedLoading = false.obs;
  final browsedError = Rxn<TrText>();

  /// Latest device status, or null when hidden or not available.
  final stats = Rxn<DeviceStats>();

  /// Showing sample data instead of RetroAchievements (see [startDemo]).
  final demo = false.obs;

  /// The game being played and its subsets (base first). Empty or a single
  /// entry when there is nothing to switch to.
  final achievementSets = <SystemGame>[].obs;

  /// Game RetroAchievements reports as being played (may differ from [game]
  /// when the user picked a subset).
  int? _reportedGameId;

  /// Set picked for [_reportedGameId], or null for its own set.
  int? _pickedSetId;

  /// Systems' game lists, to find subsets without asking again.
  final Map<int, List<SystemGame>> _systemGames = {};

  bool _pollAgain = false;

  Timer? _timer;
  Timer? _bannerTimer;
  Timer? _appearanceTimer;
  Timer? _demoTimer;
  Timer? _statsTimer;
  bool _busy = false;
  Set<int>? _knownUnlocked;
  bool _appearanceApplied = false;

  /// Achievements of the current game that pass the selected filter.
  List<Achievement> get visibleAchievements => filtered(game.value);

  /// Achievements of [g] that pass the selected filter.
  List<Achievement> filtered(GameProgress? g) {
    if (g == null) return const [];
    final hardcore = settings.value.hardcore;
    final f = filter.value;
    return g.achievements.where((a) {
      final unlocked = a.isUnlocked(hardcore: hardcore);
      return switch (f) {
        CompanionFilter.locked => !unlocked,
        CompanionFilter.unlocked => unlocked,
        CompanionFilter.all => true,
      };
    }).toList();
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    start();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _timer = null;
    _appearanceTimer?.cancel();
    _appearanceTimer = null;
    _demoTimer?.cancel();
    _demoTimer = null;
    _statsTimer?.cancel();
    _statsTimer = null;
    _bannerTimer?.cancel();
    _bannerTimer = null;
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Don't poll while the screen is off or the companion is hidden.
    if (state == AppLifecycleState.resumed) {
      start();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _timer?.cancel();
      _timer = null;
      _appearanceTimer?.cancel();
      _appearanceTimer = null;
      _statsTimer?.cancel();
      _statsTimer = null;
    }
  }

  void setFilter(CompanionFilter f) => filter.value = f;

  /// Shows the played games and loads them (again) from RetroAchievements.
  Future<void> openLibrary() async {
    page.value = CompanionPage.library;
    await refreshLibrary();
  }

  Future<void> refreshLibrary() async {
    final s = settings.value;
    if (!s.hasCredentials || libraryLoading.value) return;
    libraryLoading.value = true;
    libraryError.value = null;
    try {
      final games = await _client.getRecentlyPlayedGames(username: s.username, apiKey: s.apiKey);
      if (!isClosed) recentGames.assignAll(games);
    } on RaApiException catch (e) {
      if (!isClosed) libraryError.value = e.text;
    } finally {
      if (!isClosed) libraryLoading.value = false;
    }
  }

  /// Shows one played game's achievements and the user's progress in it.
  Future<void> openGame(int gameId) async {
    final s = settings.value;
    if (!s.hasCredentials) return;
    page.value = CompanionPage.libraryGame;
    // Already the game being played: no need to ask again.
    final current = game.value;
    if (current != null && current.id == gameId) {
      browsedGame.value = current;
      browsedError.value = null;
      return;
    }
    browsedGame.value = null;
    browsedError.value = null;
    browsedLoading.value = true;
    try {
      final g = await _client.getGameProgress(gameId, username: s.username, apiKey: s.apiKey);
      if (!isClosed && page.value == CompanionPage.libraryGame) browsedGame.value = g;
    } on RaApiException catch (e) {
      if (!isClosed) browsedError.value = e.text;
    } finally {
      if (!isClosed) browsedLoading.value = false;
    }
  }

  void backToLibrary() => page.value = CompanionPage.library;

  void showCurrent() => page.value = CompanionPage.current;

  /// Shows the achievements of [setId] (the game being played or one of its
  /// subsets) and remembers the pick for that game.
  Future<void> selectAchievementSet(int setId) async {
    final reported = _reportedGameId;
    if (reported == null || demo.value || setId == game.value?.id) return;
    _pickedSetId = setId == reported ? null : setId;
    await _store.saveAchievementSet(reported, _pickedSetId);
    await poll();
  }

  /// Looks up the subsets of [g] on its system. Optional: on failure the
  /// companion just keeps showing the one set.
  Future<void> _findAchievementSets(GameProgress g, String apiKey) async {
    if (g.consoleId <= 0) return;
    try {
      final games = _systemGames[g.consoleId] ??=
          await _client.getSystemGames(g.consoleId, apiKey: apiKey);
      if (!isClosed) achievementSets.assignAll(achievementSetsOf(g.title, games));
    } on RaApiException {
      // Try again when the game changes.
    }
  }

  void dismissBanner() {
    _bannerTimer?.cancel();
    banner.value = null;
  }

  /// Shows a sample game so the screen can be tried without playing anything.
  /// Polling pauses; a sample achievement unlocks after [demoUnlockDelay].
  void startDemo() {
    if (isClosed) return;
    page.value = CompanionPage.current;
    demo.value = true;
    error.value = null;
    achievementSets.clear();
    presence.value = UserPresence(
      user: settings.value.username,
      lastGameId: kDemoGameId,
      richPresence: 'demo_rich_presence'.tr,
      lastSeen: _now().toUtc(),
    );
    game.value = demoGame();
    loaded.value = true;
    _demoTimer?.cancel();
    _demoTimer = Timer(demoUnlockDelay, () {
      if (isClosed || !demo.value) return;
      final unlocked = demoGame(unlockDemoAchievement: true);
      game.value = unlocked;
      _showBanner(unlocked.achievements.firstWhere((a) => a.id == kDemoUnlockId));
    });
  }

  /// Back to the real data.
  Future<void> stopDemo() async {
    _demoTimer?.cancel();
    _demoTimer = null;
    _bannerTimer?.cancel();
    banner.value = null;
    demo.value = false;
    presence.value = null;
    game.value = null;
    _knownUnlocked = null;
    _reportedGameId = null;
    await start();
  }

  Future<void> start() async {
    _timer?.cancel();
    _statsTimer?.cancel();
    _statsTimer = Timer.periodic(deviceStatsInterval, (_) => readDeviceStats());
    await poll();
    if (isClosed) return;
    _timer?.cancel(); // start() may have been called twice while awaiting.
    _timer = _periodic(settings.value);
    _appearanceTimer?.cancel();
    _appearanceTimer = Timer.periodic(appearanceCheckInterval, (_) => checkScreenSettings());
    await readDeviceStats();
  }

  /// Picks up theme, language and status-bar changes made on the setup screen
  /// without waiting for the next (slower) RetroAchievements poll.
  Future<void> checkScreenSettings() async {
    if (isClosed) return;
    final s = await _store.load();
    final current = settings.value;
    if (isClosed) return;
    if (s.showDeviceStats != current.showDeviceStats) {
      settings.value = settings.value.copyWith(showDeviceStats: s.showDeviceStats);
      await readDeviceStats();
    }
    if (s.themeMode == current.themeMode && s.language == current.language) return;
    settings.value = settings.value.copyWith(themeMode: s.themeMode, language: s.language);
    await _appearance.apply(settings.value);
  }

  Future<void> readDeviceStats() async {
    if (isClosed) return;
    if (!settings.value.showDeviceStats) {
      stats.value = null;
      return;
    }
    final s = await _deviceStats.read();
    if (!isClosed) stats.value = s;
  }

  Timer _periodic(AppSettings s) => Timer.periodic(
    Duration(seconds: s.hasCredentials ? s.pollSeconds : noCredentialsPollSeconds),
    (_) => poll(),
  );

  Future<void> _reloadSettings() async {
    final old = settings.value;
    final s = await _store.load();
    final credentialsChanged = s.username != old.username || s.apiKey != old.apiKey;
    final pollChanged = s.pollSeconds != old.pollSeconds;
    settings.value = s;

    // Theme and language may have been changed on the setup screen.
    if (s.themeMode != old.themeMode || s.language != old.language || !_appearanceApplied) {
      _appearanceApplied = true;
      await _appearance.apply(s);
    }

    if (credentialsChanged) {
      presence.value = null;
      game.value = null;
      _knownUnlocked = null;
      _reportedGameId = null;
      achievementSets.clear();
      // Another account's games: forget them.
      recentGames.clear();
      browsedGame.value = null;
      page.value = CompanionPage.current;
    }
    // Restart the timer with the new interval (or once credentials appear).
    if (_timer != null && (pollChanged || old.hasCredentials != s.hasCredentials)) {
      _timer?.cancel();
      _timer = _periodic(s);
    }
  }

  Future<void> poll() async {
    if (isClosed || demo.value) return;
    if (_busy) {
      // A set was picked mid-poll: load it right after.
      _pollAgain = true;
      return;
    }
    _busy = true;
    try {
      await _reloadSettings();
      final s = settings.value;
      if (!s.hasCredentials) {
        loaded.value = true;
        return;
      }

      final p = await _client.getPresence(username: s.username, apiKey: s.apiKey);
      final reported = p.lastGameId;
      final gameChanged = reported != _reportedGameId;
      if (gameChanged) {
        _reportedGameId = reported;
        _pickedSetId = reported == null ? null : await _store.loadAchievementSet(reported);
        achievementSets.clear();
      }
      final gameId = _pickedSetId ?? reported;
      GameProgress? current = game.value;

      if (gameId == null) {
        current = null;
        _knownUnlocked = null;
      } else {
        final fresh = await _client.getGameProgress(gameId, username: s.username, apiKey: s.apiKey);
        if (gameChanged) await _findAchievementSets(fresh, s.apiKey);
        final unlockedNow = fresh.unlockedIds(hardcore: s.hardcore);
        final known = _knownUnlocked;
        if (current != null && current.id == fresh.id && known != null) {
          final newOnes = fresh.achievements
              .where((a) => unlockedNow.contains(a.id) && !known.contains(a.id))
              .toList();
          if (newOnes.isNotEmpty) _showBanner(newOnes.last);
        }
        _knownUnlocked = unlockedNow;
        current = fresh;
      }

      if (isClosed || demo.value) return;
      presence.value = p;
      game.value = current;
      error.value = null;
      loaded.value = true;
    } on RaApiException catch (e) {
      if (isClosed || demo.value) return;
      error.value = e.text;
      loaded.value = true;
    } finally {
      _busy = false;
    }
    if (_pollAgain) {
      _pollAgain = false;
      await poll();
    }
  }

  void _showBanner(Achievement a) {
    if (isClosed) return;
    _bannerTimer?.cancel();
    banner.value = a;
    _bannerTimer = Timer(bannerDuration, () => banner.value = null);
  }
}
