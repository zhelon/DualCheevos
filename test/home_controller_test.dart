// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:dualcheevos/src/display_service.dart';
import 'package:dualcheevos/src/home_controller.dart';
import 'package:dualcheevos/src/ra_client.dart';
import 'package:dualcheevos/src/settings_store.dart';
import 'package:dualcheevos/src/translations.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'fakes/fakes.dart';

const _main = DisplayInfo(id: 0, name: 'Built-in', isDefault: true, width: 1920, height: 1080);
const _second = DisplayInfo(id: 2, name: 'Bottom', isDefault: false, width: 1080, height: 1240);

void main() {
  late FakeSettingsStore store;
  late FakeRaClient client;
  late FakeDisplayService displays;
  late FakeAppearanceService appearance;

  setUp(() {
    store = FakeSettingsStore();
    client = FakeRaClient();
    displays = FakeDisplayService(displays: const [_main, _second]);
    appearance = FakeAppearanceService();
  });

  tearDown(Get.reset);

  Future<HomeController> create() async {
    final c = Get.put(HomeController(
      store: store,
      client: client,
      displays: displays,
      appearance: appearance,
    ));
    await pumpEventQueue();
    return c;
  }

  test('loads saved settings and picks the second screen', () async {
    store.settings = const AppSettings(username: 'Player', apiKey: 'key', hardcore: true);
    final c = await create();
    expect(c.userCtrl.text, 'Player');
    expect(c.keyCtrl.text, 'key');
    expect(c.settings.value.hardcore, isTrue);
    expect(c.screens, hasLength(2));
    expect(c.selectedDisplay.value, 2);
    expect(c.canOpenCompanion, isTrue);
  });

  test('the app bar button opens and closes the companion', () async {
    final c = await create();
    expect(c.companionOpen.value, isFalse);

    await c.toggleCompanion();
    expect(displays.launched, [2]);
    expect(c.companionOpen.value, isTrue);

    await c.toggleCompanion();
    expect(displays.companionOpen, isFalse);
    expect(c.companionOpen.value, isFalse);
  });

  test('knows when the companion is already open or closed elsewhere', () async {
    displays.companionOpen = true;
    final c = await create();
    expect(c.companionOpen.value, isTrue);

    displays.setCompanionOpen(false); // closed from the other screen
    expect(c.companionOpen.value, isFalse);
  });

  test('Sign in asks for missing credentials', () async {
    final c = await create();
    await c.saveAndCheck();
    expect(c.status.value, const TrText('enter_credentials'));
    expect(c.statusOk.value, isFalse);
    expect(client.calls, isEmpty);
    expect(store.saves, 0);
  });

  test('Sign in saves trimmed credentials when they work', () async {
    final c = await create();
    c.userCtrl.text = ' Player ';
    c.keyCtrl.text = ' key ';
    await c.saveAndCheck();
    expect(c.status.value, isNull);
    expect(c.statusOk.value, isTrue);
    expect(c.showAccountForm, isFalse, reason: 'signed in: the form hides');
    expect(c.checking.value, isFalse);
    expect(store.settings.username, 'Player');
    expect(store.settings.apiKey, 'key');
  });

  test('Sign in does not save bad credentials', () async {
    client.failure = const RaApiException('error_auth', statusCode: 401);
    final c = await create();
    c.userCtrl.text = 'Player';
    c.keyCtrl.text = 'wrong';
    await c.saveAndCheck();
    expect(c.status.value?.key, 'error_auth');
    expect(c.statusOk.value, isFalse);
    expect(store.saves, 0);
  });

  test('a saved account starts signed in', () async {
    store.settings = const AppSettings(username: 'Player', apiKey: 'key');
    final c = await create();
    expect(c.showAccountForm, isFalse);
  });

  test('change account shows the form again and cancel hides it', () async {
    store.settings = const AppSettings(username: 'Player', apiKey: 'key');
    final c = await create();
    c.editAccount();
    expect(c.showAccountForm, isTrue);
    expect(c.userCtrl.text, 'Player');
    c.cancelEditAccount();
    expect(c.showAccountForm, isFalse);
  });

  test('sign out forgets the account but keeps the other settings', () async {
    store.settings = const AppSettings(username: 'Player', apiKey: 'key', hardcore: true);
    final c = await create();
    await c.signOut();
    expect(c.showAccountForm, isTrue);
    expect(store.settings.hasCredentials, isFalse);
    expect(store.settings.hardcore, isTrue);
    expect(c.userCtrl.text, isEmpty);
    expect(c.canOpenCompanion, isTrue, reason: 'the companion can still show the demo');
  });

  test('hardcore and refresh interval are saved right away', () async {
    final c = await create();
    await c.setHardcore(true);
    await c.setPollSeconds(60);
    expect(store.settings.hardcore, isTrue);
    expect(store.settings.pollSeconds, 60);
  });

  test('theme and language are saved and applied right away', () async {
    final c = await create();
    await c.setThemeMode(ThemeMode.light);
    await c.setLanguage(AppLanguage.es);
    expect(store.settings.themeMode, ThemeMode.light);
    expect(store.settings.language, AppLanguage.es);
    expect(appearance.applied.last.themeMode, ThemeMode.light);
    expect(appearance.applied.last.language, AppLanguage.es);
  });

  test('opening the companion remembers the display', () async {
    store.settings = const AppSettings(username: 'Player', apiKey: 'key');
    final c = await create();
    c.selectDisplay(0);
    await c.openCompanion();
    expect(displays.launched, [0]);
    expect(store.settings.companionDisplayId, 0);
  });
}
