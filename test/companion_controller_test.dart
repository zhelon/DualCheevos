// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:dualcheevos/src/companion_controller.dart';
import 'package:dualcheevos/src/models.dart';
import 'package:dualcheevos/src/ra_client.dart';
import 'package:dualcheevos/src/settings_store.dart';
import 'package:dualcheevos/src/translations.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'fakes/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSettingsStore store;
  late FakeRaClient client;
  late FakeAppearanceService appearance;
  late FakeDeviceStatsService deviceStats;
  late FakeEmulatorService emulators;

  setUp(() {
    store = FakeSettingsStore(const AppSettings(username: 'Player', apiKey: 'key'));
    client = FakeRaClient();
    appearance = FakeAppearanceService();
    deviceStats = FakeDeviceStatsService();
    emulators = FakeEmulatorService();
  });

  tearDown(Get.reset);

  Future<CompanionController> create() async {
    final c = Get.put(CompanionController(
      store: store,
      client: client,
      appearance: appearance,
      deviceStats: deviceStats,
      emulators: emulators,
    ));
    await pumpEventQueue();
    return c;
  }

  test('without credentials it loads but never calls the API', () async {
    store.settings = const AppSettings();
    final c = await create();
    expect(c.loaded.value, isTrue);
    expect(c.settings.value.hasCredentials, isFalse);
    expect(client.calls, isEmpty);
    Get.delete<CompanionController>();
  });

  test('loads presence and the current game', () async {
    client.presence = const UserPresence(user: 'Player', lastGameId: 1, richPresence: 'World 1-1');
    client.game = gameWith([achievement(1, unlocked: true), achievement(2)]);
    final c = await create();

    expect(c.game.value?.id, 1);
    expect(c.presence.value?.richPresence, 'World 1-1');
    expect(c.error.value, isNull);
    expect(c.visibleAchievements.map((a) => a.id), [2]);

    c.setFilter(CompanionFilter.unlocked);
    expect(c.visibleAchievements.map((a) => a.id), [1]);
    c.setFilter(CompanionFilter.all);
    expect(c.visibleAchievements.map((a) => a.id), [1, 2]);
    Get.delete<CompanionController>();
  });

  test('Missable shows only missables still locked', () async {
    client.presence = const UserPresence(user: 'Player', lastGameId: 1, richPresence: '');
    client.game = gameWith([
      achievement(1, type: AchievementType.missable),
      achievement(2, unlocked: true, type: AchievementType.missable),
      achievement(3),
    ]);
    final c = await create();
    final g = c.game.value!;
    expect(c.missableLeft(g), 1);

    c.setFilter(CompanionFilter.missable);
    expect(c.visibleAchievements.map((a) => a.id), [1]);

    // Once none are left the tab is gone: fall back to "To do".
    client.game = gameWith([
      achievement(1, unlocked: true, type: AchievementType.missable),
      achievement(3),
    ]);
    await c.poll();
    expect(c.missableLeft(c.game.value!), 0);
    expect(c.effectiveFilter(c.game.value!), CompanionFilter.locked);
    expect(c.visibleAchievements.map((a) => a.id), [3]);
    Get.delete<CompanionController>();
  });

  test('remembers the collapsed header', () async {
    store.headerCollapsed = true;
    final c = await create();
    expect(c.headerCollapsed.value, isTrue);

    await c.toggleHeader();
    expect(c.headerCollapsed.value, isFalse);
    expect(store.headerCollapsed, isFalse);
    Get.delete<CompanionController>();
  });

  test('shows a banner for a new unlock, not on first load', () async {
    client.presence = const UserPresence(user: 'Player', lastGameId: 1, richPresence: '');
    client.game = gameWith([achievement(1), achievement(2)]);
    final c = await create();
    expect(c.banner.value, isNull);

    client.game = gameWith([achievement(1), achievement(2, unlocked: true)]);
    await c.poll();
    expect(c.banner.value?.id, 2);
    Get.delete<CompanionController>();
  });

  test('hardcore mode ignores softcore unlocks', () async {
    store.settings = store.settings.copyWith(hardcore: true);
    client.presence = const UserPresence(user: 'Player', lastGameId: 1, richPresence: '');
    client.game = gameWith([achievement(1)]);
    final c = await create();

    client.game = gameWith([achievement(1, unlocked: true)]);
    await c.poll();
    expect(c.banner.value, isNull);

    client.game = gameWith([achievement(1, unlocked: true, hardcore: true)]);
    await c.poll();
    expect(c.banner.value?.id, 1);
    Get.delete<CompanionController>();
  });

  test('keeps the last game and shows the error when the API fails', () async {
    client.presence = const UserPresence(user: 'Player', lastGameId: 1, richPresence: '');
    client.game = gameWith([achievement(1)]);
    final c = await create();

    client.failure = const RaApiException('error_rate_limit', statusCode: 429);
    await c.poll();
    expect(c.game.value?.id, 1);
    expect(c.error.value, const TrText('error_rate_limit', {'code': '429'}));
    Get.delete<CompanionController>();
  });

  test('clears the game when the credentials change on the other screen', () async {
    client.presence = const UserPresence(user: 'Player', lastGameId: 1, richPresence: '');
    client.game = gameWith([achievement(1)]);
    final c = await create();
    expect(c.game.value, isNotNull);

    store.settings = const AppSettings(username: 'Other', apiKey: 'key2');
    client.presence = const UserPresence(user: 'Other', lastGameId: null, richPresence: '');
    await c.poll();
    expect(c.game.value, isNull);
    expect(client.calls.last, 'presence:Other');
    Get.delete<CompanionController>();
  });

  test('applies the saved theme and language on start', () async {
    store.settings = store.settings.copyWith(themeMode: ThemeMode.dark, language: AppLanguage.es);
    await create();
    expect(appearance.applied.last.themeMode, ThemeMode.dark);
    expect(appearance.applied.last.language, AppLanguage.es);
    Get.delete<CompanionController>();
  });

  test('picks up theme and language changes from the other screen', () async {
    final c = await create();
    final applies = appearance.applied.length;

    await c.checkScreenSettings();
    expect(appearance.applied.length, applies, reason: 'nothing changed');

    store.settings = store.settings.copyWith(themeMode: ThemeMode.light, language: AppLanguage.en);
    await c.checkScreenSettings();
    expect(appearance.applied.length, applies + 1);
    expect(c.settings.value.themeMode, ThemeMode.light);
    expect(c.settings.value.language, AppLanguage.en);
    Get.delete<CompanionController>();
  });

  test('reads device stats, and stops when the status bar is turned off', () async {
    final c = await create();
    expect(c.stats.value?.batteryLevel, 85);

    store.settings = store.settings.copyWith(showDeviceStats: false);
    await c.checkScreenSettings();
    expect(c.stats.value, isNull);
    final reads = deviceStats.reads;
    await c.readDeviceStats();
    expect(deviceStats.reads, reads, reason: 'hidden: no reads');
    Get.delete<CompanionController>();
  });

  test('My games lists played games and opens one', () async {
    client.recentGames = [
      RecentGame.fromJson({'GameID': 7, 'Title': 'Seven', 'NumPossibleAchievements': 2}),
      RecentGame.fromJson({'GameID': 8, 'Title': 'Eight'}),
    ];
    client.gamesById[7] = gameWith([achievement(1, unlocked: true), achievement(2)], id: 7);
    final c = await create();

    await c.openLibrary();
    expect(c.page.value, CompanionPage.library);
    expect(c.recentGames.map((g) => g.id), [7, 8]);

    await c.openGame(7);
    expect(c.page.value, CompanionPage.libraryGame);
    expect(c.browsedGame.value?.id, 7);
    expect(c.filtered(c.browsedGame.value).map((a) => a.id), [2]);

    c.backFromGame();
    expect(c.page.value, CompanionPage.library);
    c.showCurrent();
    expect(c.page.value, CompanionPage.current);
    Get.delete<CompanionController>();
  });

  test('opening the game being played reuses it', () async {
    client.presence = const UserPresence(user: 'Player', lastGameId: 1, richPresence: '');
    client.game = gameWith([achievement(1)]);
    final c = await create();
    final calls = client.calls.length;
    await c.openGame(1);
    expect(c.browsedGame.value?.id, 1);
    expect(client.calls.length, calls, reason: 'no extra request');
    Get.delete<CompanionController>();
  });

  test('My games shows the error when it cannot load', () async {
    final c = await create();
    client.failure = const RaApiException('error_network');
    await c.openLibrary();
    expect(c.libraryError.value?.key, 'error_network');
    expect(c.libraryLoading.value, isFalse);
    Get.delete<CompanionController>();
  });

  group('Subsets', () {
    const base = 'Pokemon Yellow Version';
    const shiny = 'Pokemon Yellow Version [Subset - Shiny]';

    setUp(() {
      client.presence = const UserPresence(user: 'Player', lastGameId: 1, richPresence: '');
      client.gamesById[1] = gameWith([achievement(1)], title: base, consoleId: 4);
      client.gamesById[2] = gameWith([achievement(7)], id: 2, title: shiny, consoleId: 4);
      client.systemGames[4] = const [
        SystemGame(id: 2, title: shiny, numAchievements: 1),
        SystemGame(id: 1, title: base, numAchievements: 1),
        SystemGame(id: 3, title: 'Pokemon Red Version', numAchievements: 50),
      ];
    });

    test('finds the subsets of the game being played, once', () async {
      final c = await create();
      expect(c.achievementSets.map((g) => g.id), [1, 2]);
      await c.poll();
      expect(client.calls.where((x) => x == 'system:4'), hasLength(1));
      Get.delete<CompanionController>();
    });

    test('switching to a subset shows it and remembers it for that game', () async {
      final c = await create();
      await c.selectAchievementSet(2);
      expect(c.game.value?.id, 2);
      expect(c.banner.value, isNull, reason: 'switching sets is not an unlock');
      expect(store.achievementSets, {1: 2});

      await c.poll();
      expect(c.game.value?.id, 2, reason: 'the pick sticks between polls');

      await c.selectAchievementSet(1);
      expect(c.game.value?.id, 1);
      expect(store.achievementSets, isEmpty);
      Get.delete<CompanionController>();
    });

    test('opens the picked subset next time the game is played', () async {
      store.achievementSets[1] = 2;
      final c = await create();
      expect(c.game.value?.id, 2);
      expect(c.achievementSets.map((g) => g.id), [1, 2]);
      Get.delete<CompanionController>();
    });

    test('no picker when the game list cannot load', () async {
      client.systemGames.clear();
      final c = await create();
      expect(c.achievementSets, isEmpty);
      expect(c.game.value?.id, 1);
      Get.delete<CompanionController>();
    });
  });

  group('Pinned game', () {
    setUp(() {
      client.presence = UserPresence(
        user: 'Player',
        lastGameId: 1,
        richPresence: 'World 1-1',
        lastSeen: DateTime.now().toUtc().subtract(const Duration(days: 30)),
      );
      client.gamesById[1] = gameWith([achievement(1)]);
      client.gamesById[5] = gameWith(
        [achievement(50)],
        id: 5,
        title: 'God of War',
        consoleId: 41,
      );
      client.gamesById[6] = gameWith([achievement(60)], id: 6, title: 'Cocoon');
    });

    test(
      'a pinned game replaces what RetroAchievements reports, until unpinned',
      () async {
        final c = await create();
        expect(c.game.value?.id, 1);

        await c.pinGame(5);
        expect(c.game.value?.id, 5);
        expect(c.pinned.value?.gameId, 5);
        expect(store.pinnedGame?.gameId, 5);
        expect(c.page.value, CompanionPage.current);
        expect(c.banner.value, isNull, reason: 'pinning is not an unlock');

        await c.poll();
        expect(c.game.value?.id, 5, reason: 'the pin sticks between polls');
        expect(
          c.detectedGame.value,
          isNull,
          reason: 'activity before the pin is not offered',
        );

        await c.unpinGame();
        expect(c.game.value?.id, 1);
        expect(store.pinnedGame, isNull);
        Get.delete<CompanionController>();
      },
    );

    test('a pin saved earlier is used on start', () async {
      store.pinnedGame = PinnedGame(gameId: 5, pinnedAt: DateTime.utc(2026));
      final c = await create();
      expect(c.game.value?.id, 5);
      Get.delete<CompanionController>();
    });

    test('offers a game played after the pin, and can keep the pin', () async {
      final c = await create();
      await c.pinGame(5);
      client.presence = UserPresence(
        user: 'Player',
        lastGameId: 6,
        richPresence: '',
        lastSeen: DateTime.now().toUtc().add(const Duration(minutes: 1)),
      );
      await c.poll();
      expect(c.game.value?.id, 5);
      expect(c.detectedGame.value?.title, 'Cocoon');
      expect(c.playingNow, isFalse, reason: 'the activity is in another game');

      c.dismissDetectedGame();
      await c.poll();
      expect(c.detectedGame.value, isNull, reason: 'not offered again');
      Get.delete<CompanionController>();
    });

    test('switching to the detected game unpins', () async {
      final c = await create();
      await c.pinGame(5);
      client.presence = UserPresence(
        user: 'Player',
        lastGameId: 6,
        richPresence: '',
        lastSeen: DateTime.now().toUtc().add(const Duration(minutes: 1)),
      );
      await c.poll();
      await c.unpinGame();
      expect(c.game.value?.id, 6);
      expect(c.detectedGame.value, isNull);
      expect(c.playingNow, isTrue);
      Get.delete<CompanionController>();
    });

    test('playing the pinned game counts as live', () async {
      final c = await create();
      await c.pinGame(5);
      client.presence = UserPresence(
        user: 'Player',
        lastGameId: 5,
        richPresence: '',
        lastSeen: DateTime.now().toUtc().add(const Duration(minutes: 1)),
      );
      await c.poll();
      expect(c.playingNow, isTrue);
      expect(c.detectedGame.value, isNull);
      Get.delete<CompanionController>();
    });
  });

  group('Search', () {
    setUp(() {
      client.consoles = const [RaConsole(id: 41, name: 'PlayStation Portable')];
      client.systemGames[41] = const [
        SystemGame(
          id: 5,
          title: 'God of War: Chains of Olympus',
          numAchievements: 39,
        ),
        SystemGame(id: 7, title: 'Daxter', numAchievements: 30),
        SystemGame(id: 8, title: 'Daxter [Subset - Bonus]', numAchievements: 3),
      ];
    });

    test(
      'loads systems, then games of the picked system, filtered by title',
      () async {
        final c = await create();
        await c.openSearch();
        expect(c.page.value, CompanionPage.search);
        expect(c.consoles.map((x) => x.id), [41]);
        expect(
          c.searchConsoleId.value,
          isNull,
          reason: 'no current game to start from',
        );

        await c.selectSearchConsole(41);
        expect(c.searchResults.map((g) => g.id), [
          7,
          5,
        ], reason: 'by title, no subsets');
        c.setSearchQuery('god of');
        expect(c.searchResults.map((g) => g.id), [5]);

        await c.selectSearchConsole(41);
        expect(
          client.calls.where((x) => x == 'system:41'),
          hasLength(1),
          reason: 'cached',
        );
        Get.delete<CompanionController>();
      },
    );

    test('starts on the system of the current game', () async {
      client.presence = const UserPresence(
        user: 'Player',
        lastGameId: 5,
        richPresence: '',
      );
      client.game = gameWith([achievement(1)], id: 5, consoleId: 41);
      final c = await create();
      await c.openSearch();
      expect(c.searchConsoleId.value, 41);
      expect(c.searchResults, isNotEmpty);
      Get.delete<CompanionController>();
    });

    test('a game opened from the search goes back to the search', () async {
      client.gamesById[5] = gameWith([achievement(1)], id: 5);
      final c = await create();
      await c.openSearch();
      await c.openGame(5);
      expect(c.page.value, CompanionPage.libraryGame);
      c.backFromGame();
      expect(c.page.value, CompanionPage.search);
      Get.delete<CompanionController>();
    });

    test('shows the error when systems cannot load', () async {
      final c = await create();
      client.failure = const RaApiException('error_network');
      await c.openSearch();
      expect(c.searchError.value?.key, 'error_network');
      expect(c.searchLoading.value, isFalse);
      Get.delete<CompanionController>();
    });
  });

  test('finds the open emulator only with usage access', () async {
    emulators.emulator = 'PPSSPP';
    final c = await create();
    expect(c.emulatorAccess.value, isFalse);
    expect(c.openEmulator.value, isNull);

    emulators.access = true;
    await c.poll();
    expect(c.emulatorAccess.value, isTrue);
    expect(c.openEmulator.value, 'PPSSPP');

    await c.allowEmulatorDetection();
    expect(emulators.settingsOpened, 1);
    Get.delete<CompanionController>();
  });

  test('onClose stops polling', () async {
    final c = await create();
    await Get.delete<CompanionController>();
    expect(c.isClosed, isTrue);
    final before = client.calls.length;
    await c.poll();
    expect(client.calls.length, before);
  });
}
