// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:dualcheevos/main.dart';
import 'package:dualcheevos/src/app_theme.dart';
import 'package:dualcheevos/src/appearance_service.dart';
import 'package:dualcheevos/src/companion_controller.dart';
import 'package:dualcheevos/src/device_stats_service.dart';
import 'package:dualcheevos/src/display_service.dart';
import 'package:dualcheevos/src/emulator_service.dart';
import 'package:dualcheevos/src/home_controller.dart';
import 'package:dualcheevos/src/models.dart';
import 'package:dualcheevos/src/ra_client.dart';
import 'package:dualcheevos/src/settings_store.dart';
import 'package:dualcheevos/src/update_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'fakes/fakes.dart';

/// Registers fakes instead of the real services.
///
/// Note: [register] must use a block body. With `() => Get.put(x)` the `void`
/// return type makes Dart infer `Get.put<void>`, which registers nothing useful.
class _TestBinding extends Bindings {
  _TestBinding(this.register);

  final void Function() register;

  @override
  void dependencies() => register();
}

/// Runs [action] while pumping frames: Get.updateLocale() waits for a frame
/// (it reassembles the app), so awaiting it without pumping would hang.
Future<void> _settle(WidgetTester tester, Future<void> action) async {
  await tester.pumpAndSettle();
  await action;
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() {
    Get.reset();
    // GetX keeps these outside the instance container, so reset them by hand.
    Get.rootController.themeMode = null;
    Get.locale = null;
  });

  group('HomeView', () {
    testWidgets('Sign in shows the connected user', (tester) async {
      final store = FakeSettingsStore();
      final client = FakeRaClient();
      await tester.pumpWidget(DualCheevosApp(
        binding: _TestBinding(() {
          Get.put(HomeController(
            store: store,
            client: client,
            displays: FakeDisplayService(),
            appearance: FakeAppearanceService(),
          ));
        }),
      ));
      await tester.pumpAndSettle();
      expect(find.text('No displays found.'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.byIcon(Icons.coffee)),
        findsOneWidget,
        reason: 'Ko-fi button in the app bar',
      );

      await tester.enterText(find.widgetWithText(TextField, 'Username'), 'Player');
      await tester.enterText(find.widgetWithText(TextField, 'Web API key'), 'key');
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();

      expect(find.text('Signed in to RetroAchievements'), findsOneWidget);
      expect(find.text('Player'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Username'), findsNothing);
      expect(store.settings.username, 'Player');

      await tester.tap(find.text('Change account'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Username'), findsOneWidget);
    });

    testWidgets('app bar play button opens the companion and stop closes it', (tester) async {
      final displays = FakeDisplayService(
        displays: const [
          DisplayInfo(id: 0, name: 'Built-in', isDefault: true, width: 1920, height: 1080),
          DisplayInfo(id: 2, name: 'Bottom', isDefault: false, width: 1080, height: 1240),
        ],
      );
      await tester.pumpWidget(DualCheevosApp(
        binding: _TestBinding(() {
          Get.put(HomeController(
            store: FakeSettingsStore(),
            client: FakeRaClient(),
            displays: displays,
            appearance: FakeAppearanceService(),
          ));
        }),
      ));
      await tester.pumpAndSettle();
      final inAppBar = find.descendant(of: find.byType(AppBar), matching: find.byIcon(Icons.play_arrow));
      expect(inAppBar, findsOneWidget);

      await tester.tap(inAppBar);
      await tester.pumpAndSettle();
      expect(displays.launched, [2]);
      final stop = find.descendant(of: find.byType(AppBar), matching: find.byIcon(Icons.stop));
      expect(stop, findsOneWidget);

      await tester.tap(stop);
      await tester.pumpAndSettle();
      expect(displays.companionOpen, isFalse);
      expect(inAppBar, findsOneWidget);
    });

    testWidgets('shows a snackbar when the companion cannot open', (tester) async {
      // Tall enough to show the whole settings list without scrolling.
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(DualCheevosApp(
        binding: _TestBinding(() {
          Get.put(HomeController(
            store: FakeSettingsStore(const AppSettings(username: 'Player', apiKey: 'key')),
            client: FakeRaClient(),
            displays: FakeDisplayService(
              displays: const [
                DisplayInfo(id: 0, name: 'Built-in', isDefault: true, width: 1, height: 1),
              ],
              launchError: PlatformException(code: 'x', message: 'boom'),
            ),
            appearance: FakeAppearanceService(),
          ));
        }),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open companion'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Could not open the companion: boom'), findsOneWidget);

      // Let the snackbar go away so no timers are left behind.
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });
  });

  testWidgets('asks before signing out', (tester) async {
    final store = FakeSettingsStore(const AppSettings(username: 'Player', apiKey: 'key'));
    await tester.pumpWidget(DualCheevosApp(
      binding: _TestBinding(() {
        Get.put(HomeController(
          store: store,
          client: FakeRaClient(),
          displays: FakeDisplayService(),
          appearance: FakeAppearanceService(),
        ));
      }),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Signed in to RetroAchievements'), findsOneWidget);

    // Cancel keeps the account.
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsNothing);
    expect(find.text('Signed in to RetroAchievements'), findsOneWidget);
    expect(store.settings.hasCredentials, isTrue);

    // Confirm removes it.
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Signed in to RetroAchievements'), findsNothing);
    expect(find.widgetWithText(TextField, 'Username'), findsOneWidget);
    expect(store.settings.hasCredentials, isFalse);
  });

  testWidgets('warns when Android opens the companion on another screen', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(DualCheevosApp(
      binding: _TestBinding(() {
        Get.put(HomeController(
          store: FakeSettingsStore(const AppSettings(username: 'Player', apiKey: 'key')),
          client: FakeRaClient(),
          displays: FakeDisplayService(displays: const [
            DisplayInfo(id: 0, name: 'Top', isDefault: true, width: 1, height: 1),
            DisplayInfo(id: 2, name: 'Bottom', isDefault: false, width: 1, height: 1),
          ])
            ..landsOn = 0,
          appearance: FakeAppearanceService(),
        ));
      }),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open companion'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('on display 0 instead of 2'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 10));
  });

  group('Updates', () {
    const update = AppUpdate(
      version: '0.2.0',
      apkUrl: 'https://github.com/zhelon/DualCheevos/releases/download/v0.2.0/app.apk',
      pageUrl: 'https://github.com/zhelon/DualCheevos/releases/tag/v0.2.0',
      notes: 'Gamer UI',
    );

    Widget home(FakeUpdateService updates) => DualCheevosApp(
          binding: _TestBinding(() {
            Get.put(HomeController(
              store: FakeSettingsStore(const AppSettings(username: 'Player', apiKey: 'key')),
              client: FakeRaClient(),
              displays: FakeDisplayService(),
              appearance: FakeAppearanceService(),
              updates: updates,
            ));
          }),
        );

    testWidgets('offers a new release on launch and installs it', (tester) async {
      final updates = FakeUpdateService(update: update);
      await tester.pumpWidget(home(updates));
      await tester.pumpAndSettle();

      expect(find.text('Version 0.2.0 is available'), findsOneWidget);
      expect(find.text('Gamer UI'), findsOneWidget);
      await tester.tap(find.text('Download and install'));
      await tester.pumpAndSettle();
      expect(updates.installed, [update]);
      expect(find.text('Downloading the update…'), findsNothing);
    });

    testWidgets('"Later" closes the offer without installing', (tester) async {
      final updates = FakeUpdateService(update: update);
      await tester.pumpWidget(home(updates));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.text('Version 0.2.0 is available'), findsNothing);
      expect(updates.installed, isEmpty);
    });

    testWidgets('quiet on launch when up to date, tells when asked', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final updates = FakeUpdateService();
      await tester.pumpWidget(home(updates));
      await tester.pumpAndSettle();
      expect(updates.checks, 1);
      expect(find.text('You have the latest version.'), findsNothing);

      await tester.tap(find.text('Check for updates'));
      await tester.pumpAndSettle();
      expect(updates.checks, 2);
      expect(find.text('You have the latest version.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4)); // let the snackbar go
      await tester.pumpAndSettle();
    });
  });

  testWidgets('app bar support button scrolls to the support section', (tester) async {
    await tester.pumpWidget(DualCheevosApp(
      binding: _TestBinding(() {
        Get.put(HomeController(
          store: FakeSettingsStore(),
          client: FakeRaClient(),
          displays: FakeDisplayService(),
          appearance: FakeAppearanceService(),
        ));
      }),
    ));
    await tester.pumpAndSettle();
    final kofi = find.text('Support on Ko-fi');
    final screenHeight = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(tester.getTopLeft(kofi).dy, greaterThan(screenHeight), reason: 'starts off-screen');

    await tester.tap(find.byTooltip('Support'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(kofi).dy, lessThan(screenHeight));
  });

  group('Companion on the main screen', () {
    testWidgets('opens in-app and closes with back', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final client = FakeRaClient();
      await tester.pumpWidget(DualCheevosApp(
        binding: _TestBinding(() {
          Get.put<SettingsStore>(
              FakeSettingsStore(const AppSettings(username: 'Player', apiKey: 'key')));
          Get.put<RaClient>(client);
          Get.put<AppearanceService>(FakeAppearanceService());
          Get.put<DeviceStatsService>(FakeDeviceStatsService());
          Get.put<EmulatorService>(FakeEmulatorService());
          Get.put(HomeController(
            store: Get.find(),
            client: Get.find(),
            displays: FakeDisplayService(),
            appearance: Get.find(),
          ));
        }),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('View achievements on this screen'));
      await tester.pumpAndSettle();
      expect(find.text('My achievements'), findsOneWidget);
      expect(Get.isRegistered<CompanionController>(), isTrue);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('My achievements'), findsNothing);
      expect(Get.isRegistered<CompanionController>(), isFalse);
    });
  });

  group('Appearance', () {
    Widget home({AppSettings settings = const AppSettings()}) => DualCheevosApp(
          settings: settings,
          binding: _TestBinding(() {
            Get.put(HomeController(
              store: FakeSettingsStore(settings),
              client: FakeRaClient(),
              displays: FakeDisplayService(),
              // The real one, to check that GetX really switches theme and language.
              appearance: const AppearanceService(),
            ));
          }),
        );

    testWidgets('starts in the saved language', (tester) async {
      await tester.pumpWidget(home(settings: const AppSettings(language: AppLanguage.es)));
      await tester.pumpAndSettle();
      expect(find.text('Iniciar sesión'), findsOneWidget);
      expect(find.text('Cuenta de RetroAchievements'), findsOneWidget);
    });

    testWidgets('switches language and theme at runtime', (tester) async {
      await tester.pumpWidget(home(settings: const AppSettings(language: AppLanguage.en)));
      await tester.pumpAndSettle();
      expect(find.text('Sign in'), findsOneWidget);

      final c = Get.find<HomeController>();
      await _settle(tester, c.setLanguage(AppLanguage.es));
      expect(find.text('Iniciar sesión'), findsOneWidget);

      await _settle(tester, c.setThemeMode(ThemeMode.light));
      var theme = Theme.of(tester.element(find.text('Iniciar sesión')));
      expect(theme.brightness, Brightness.light);
      expect(theme.extension<GameColors>(), GameColors.light);

      await _settle(tester, c.setThemeMode(ThemeMode.dark));
      theme = Theme.of(tester.element(find.text('Iniciar sesión')));
      expect(theme.brightness, Brightness.dark);
    });
  });

  group('CompanionView', () {
    late FakeSettingsStore store;
    late FakeRaClient client;
    late FakeDeviceStatsService stats;
    late FakeEmulatorService emulators;

    Widget app() => CompanionApp(
          binding: _TestBinding(() {
            Get.put(CompanionController(
              store: store,
              client: client,
              appearance: FakeAppearanceService(),
              deviceStats: stats,
              emulators: emulators,
            ));
          }),
        );

    setUp(() {
      store = FakeSettingsStore(const AppSettings(username: 'Player', apiKey: 'key'));
      client = FakeRaClient();
      stats = FakeDeviceStatsService();
      emulators = FakeEmulatorService();
    });

    testWidgets('shows the device status bar', (tester) async {
      await tester.pumpWidget(app());
      await tester.pump();
      expect(find.text('85%'), findsOneWidget);
      expect(find.text('52°'), findsOneWidget);
      expect(find.text('2.4 GHz'), findsOneWidget);
      expect(find.text('680 MHz 45%'), findsOneWidget);
      expect(find.text('5.0/12.0 GB'), findsOneWidget);
      expect(find.text('34°'), findsOneWidget);
      await Get.delete<CompanionController>();
    });

    testWidgets('leaves out what the device does not expose', (tester) async {
      stats.stats = const DeviceStats(batteryLevel: 10, thermalStatus: 3);
      await tester.pumpWidget(app());
      await tester.pump();
      expect(find.text('10%'), findsOneWidget);
      expect(find.byIcon(Icons.battery_alert), findsOneWidget);
      expect(find.text('Hot: slowing down'), findsOneWidget);
      expect(find.textContaining('CPU'), findsNothing);
      expect(find.textContaining('GPU'), findsNothing);
      await Get.delete<CompanionController>();
    });

    testWidgets('My games lists games and opens one', (tester) async {
      client.recentGames = [
        RecentGame.fromJson({
          'GameID': 3537,
          'Title': 'God of War: Chains of Olympus',
          'ConsoleName': 'PlayStation Portable',
          'NumPossibleAchievements': 39,
          'NumAchieved': 9,
        }),
        RecentGame.fromJson({'GameID': 9, 'Title': 'Homebrew', 'ConsoleName': 'PSP'}),
      ];
      client.gamesById[3537] = gameWith([achievement(1), achievement(2, unlocked: true)], id: 3537);
      await tester.pumpWidget(app());
      await tester.pump();

      await tester.tap(find.text('My games'));
      await tester.pump();
      await tester.pump();
      expect(find.text('God of War: Chains of Olympus'), findsOneWidget);
      expect(find.text('9/39'), findsOneWidget);
      expect(find.text('No achievements for this game'), findsOneWidget);

      await tester.tap(find.text('God of War: Chains of Olympus'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Test Game'), findsOneWidget);
      expect(find.text('Achievement 1'), findsOneWidget);

      // The filter rebuilds the browsed game too.
      await tester.tap(find.text('Unlocked'));
      await tester.pump();
      expect(find.text('Achievement 1'), findsNothing);
      expect(find.text('Achievement 2'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pump();
      expect(find.text('Homebrew'), findsOneWidget);
      await Get.delete<CompanionController>();
    });

    testWidgets('asks to set up when there are no credentials', (tester) async {
      store.settings = const AppSettings();
      await tester.pumpWidget(app());
      await tester.pump();
      expect(find.text('Not set up yet'), findsOneWidget);
      await Get.delete<CompanionController>();
    });

    testWidgets('lists achievements, filters them and shows the unlock banner', (tester) async {
      client.presence = UserPresence(
        user: 'Player',
        lastGameId: 1,
        richPresence: 'World 1-1',
        lastSeen: DateTime.now().toUtc(),
      );
      client.game = gameWith([achievement(1, unlocked: true), achievement(2)]);
      await tester.pumpWidget(app());
      await tester.pump();

      expect(find.text('Test Game'), findsOneWidget);
      expect(find.text('Now playing'), findsOneWidget);
      expect(find.text('Live'), findsOneWidget);
      expect(find.text('World 1-1'), findsOneWidget);
      expect(find.text('Achievement 2'), findsOneWidget);
      expect(find.text('Achievement 1'), findsNothing);

      await tester.tap(find.text('All'));
      await tester.pump();
      expect(find.text('Achievement 1'), findsOneWidget);

      client.game = gameWith([achievement(1, unlocked: true), achievement(2, unlocked: true)]);
      await tester.runAsync(() => Get.find<CompanionController>().poll());
      await tester.pump();
      expect(find.text('Achievement unlocked!'), findsOneWidget);

      await Get.delete<CompanionController>();
    });

    testWidgets('collapses the header and filters missables', (tester) async {
      client.presence = UserPresence(
        user: 'Player',
        lastGameId: 1,
        richPresence: 'World 1-1',
        lastSeen: DateTime.now().toUtc(),
      );
      client.game = gameWith([
        achievement(1, type: AchievementType.missable),
        achievement(2),
      ]);
      await tester.pumpWidget(app());
      await tester.pump();

      expect(find.text('World 1-1'), findsOneWidget);
      expect(find.text('50%'), findsNothing);
      expect(find.text('0%'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.expand_less));
      await tester.pump();
      expect(find.text('World 1-1'), findsNothing);
      expect(find.text('0%'), findsNothing);
      expect(find.text('Test Game'), findsOneWidget);
      expect(store.headerCollapsed, isTrue);

      await tester.tap(find.text('Missable').first);
      await tester.pump();
      expect(find.text('Achievement 1'), findsOneWidget);
      expect(find.text('Achievement 2'), findsNothing);

      await tester.tap(find.byIcon(Icons.expand_more));
      await tester.pump();
      expect(find.text('World 1-1'), findsOneWidget);

      await Get.delete<CompanionController>();
    });

    testWidgets('hides the Missable tab when the game has none', (tester) async {
      client.presence = UserPresence(
        user: 'Player',
        lastGameId: 1,
        richPresence: '',
        lastSeen: DateTime.now().toUtc(),
      );
      client.game = gameWith([
        achievement(1),
        achievement(2, unlocked: true, type: AchievementType.missable),
      ]);
      await tester.pumpWidget(app());
      await tester.pump();
      expect(find.text('Missable'), findsNothing);
      await Get.delete<CompanionController>();
    });

    testWidgets('switches to a subset of the game being played', (tester) async {
      client.presence = UserPresence(
        user: 'Player',
        lastGameId: 1,
        richPresence: '',
        lastSeen: DateTime.now().toUtc(),
      );
      client.gamesById[1] =
          gameWith([achievement(1)], title: 'Pokemon Yellow Version', consoleId: 4);
      client.gamesById[2] = gameWith(
        [achievement(7)],
        id: 2,
        title: 'Pokemon Yellow Version [Subset - Shiny]',
        consoleId: 4,
      );
      client.systemGames[4] = const [
        SystemGame(id: 1, title: 'Pokemon Yellow Version', numAchievements: 1),
        SystemGame(id: 2, title: 'Pokemon Yellow Version [Subset - Shiny]', numAchievements: 1),
      ];
      await tester.pumpWidget(app());
      await tester.pump();

      expect(find.text('Main set'), findsOneWidget);
      expect(find.text('Achievement 1'), findsOneWidget);

      await tester.tap(find.text('Shiny'));
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
      expect(find.text('Pokemon Yellow Version [Subset - Shiny]'), findsOneWidget);
      expect(find.text('Achievement 7'), findsOneWidget);
      expect(store.achievementSets, {1: 2});

      await Get.delete<CompanionController>();
    });

    testWidgets('shows the last game, not "Now playing", when nothing runs', (tester) async {
      client.presence = UserPresence(
        user: 'Player',
        lastGameId: 1,
        richPresence: 'World 1-1',
        lastSeen: DateTime.now().toUtc().subtract(const Duration(hours: 3)),
      );
      client.game = gameWith([achievement(1)]);
      await tester.pumpWidget(app());
      await tester.pump();

      expect(find.text('Test Game'), findsOneWidget);
      expect(find.text('Last played'), findsOneWidget);
      expect(find.text('Now playing'), findsNothing);
      expect(find.text('Live'), findsNothing);
      expect(find.text('World 1-1'), findsNothing, reason: 'stale Rich Presence is hidden');
      expect(find.textContaining('Not playing right now. Last activity:'), findsOneWidget);

      await Get.delete<CompanionController>();
    });

    testWidgets('finds a game and pins it as the current one', (tester) async {
      client.presence = UserPresence(
        user: 'Player',
        lastGameId: 1,
        richPresence: '',
        lastSeen: DateTime.now().toUtc().subtract(const Duration(days: 30)),
      );
      client.game = gameWith([achievement(1)]);
      client.consoles = const [RaConsole(id: 41, name: 'PlayStation Portable')];
      client.systemGames[41] = const [
        SystemGame(
          id: 5,
          title: 'God of War: Chains of Olympus',
          numAchievements: 39,
        ),
      ];
      client.gamesById[5] = gameWith(
        [achievement(50)],
        id: 5,
        title: 'God of War: Chains of Olympus',
      );
      await tester.pumpWidget(app());
      await tester.pump();

      expect(find.textContaining('Playing something else?'), findsOneWidget);
      await tester.tap(find.text('Pick game'));
      await tester.runAsync(pumpEventQueue);
      await tester.pump();

      await tester.tap(find.byType(DropdownButton<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PlayStation Portable').last);
      await tester.runAsync(pumpEventQueue);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'chains');
      await tester.pump();
      await tester.tap(find.text('God of War: Chains of Olympus'));
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
      expect(find.text('Achievement 50'), findsOneWidget);

      await tester.tap(find.text('Pin as current game'));
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
      expect(find.text('Pinned'), findsOneWidget);
      expect(find.textContaining('Picked by you.'), findsOneWidget);
      expect(find.text('Achievement 50'), findsOneWidget);
      expect(store.pinnedGame?.gameId, 5);

      await tester.tap(find.text('Unpin'));
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
      expect(find.text('Last played'), findsOneWidget);
      expect(find.text('Achievement 1'), findsOneWidget);
      await Get.delete<CompanionController>();
    });

    testWidgets('names the open emulator when RetroAchievements sees nothing', (
      tester,
    ) async {
      client.presence = UserPresence(
        user: 'Player',
        lastGameId: 1,
        richPresence: '',
        lastSeen: DateTime.now().toUtc().subtract(const Duration(days: 30)),
      );
      client.game = gameWith([achievement(1)]);
      await tester.pumpWidget(app());
      await tester.pump();
      expect(find.text('Detect open emulator'), findsOneWidget);
      await tester.tap(find.text('Detect open emulator'));
      expect(emulators.settingsOpened, 1);

      emulators
        ..access = true
        ..emulator = 'PPSSPP';
      await tester.runAsync(() => Get.find<CompanionController>().poll());
      await tester.pump();
      expect(find.textContaining('PPSSPP is open'), findsOneWidget);
      expect(find.text('Detect open emulator'), findsNothing);
      await Get.delete<CompanionController>();
    });

    testWidgets('demo shows sample achievements and a sample unlock', (
      tester,
    ) async {
      store.settings = const AppSettings();
      await tester.pumpWidget(app());
      await tester.pump();

      await tester.tap(find.text('Try a demo'));
      await tester.pump();
      expect(find.text('Demo · sample data'), findsOneWidget);
      expect(find.text('Sample Quest'), findsOneWidget);
      expect(find.text('Treasure Hunter'), findsOneWidget);

      await tester.pump(CompanionController.demoUnlockDelay);
      expect(find.text('Achievement unlocked!'), findsOneWidget);
      // Only in the banner now: unlocked, so it left the "To do" list.
      expect(find.text('Treasure Hunter'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 500)); // entrance animation
      await tester.tap(find.text('Achievement unlocked!'));
      await tester.pump();
      expect(find.text('Achievement unlocked!'), findsNothing, reason: 'tap dismisses the banner');

      await tester.tap(find.text('Exit demo'));
      await tester.pump();
      expect(find.text('Not set up yet'), findsOneWidget);
      await Get.delete<CompanionController>();
    });
  });
}
