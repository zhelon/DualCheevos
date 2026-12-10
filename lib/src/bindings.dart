// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:get/get.dart';

import 'appearance_service.dart';
import 'companion_controller.dart';
import 'device_stats_service.dart';
import 'display_service.dart';
import 'emulator_service.dart';
import 'home_controller.dart';
import 'ra_client.dart';
import 'settings_store.dart';
import 'update_service.dart';

// Each screen runs in its own Flutter engine (and isolate), so each one has its
// own GetX container: nothing registered here is visible from the other screen.
// The only shared state is on disk, through SettingsStore (SharedPreferencesAsync).

/// Dependencies for the setup screen (MainActivity).
class HomeBinding extends Bindings {
  /// [store] lets main() reuse the store it already used to read the theme and language.
  HomeBinding({this.store});

  final SettingsStore? store;

  @override
  void dependencies() {
    Get.lazyPut<SettingsStore>(() => store ?? SettingsStore());
    Get.lazyPut<RaClient>(() => RaClient());
    Get.lazyPut<DisplayService>(() => const DisplayService());
    Get.lazyPut<AppearanceService>(() => const AppearanceService());
    Get.lazyPut<UpdateService>(() => UpdateService());
    Get.put(HomeController(
      store: Get.find(),
      client: Get.find(),
      displays: Get.find(),
      appearance: Get.find(),
      updates: Get.find<UpdateService>(),
    ));
  }
}

/// Dependencies for the companion screen (CompanionActivity).
class CompanionBinding extends Bindings {
  /// [store] lets companionMain() reuse the store it already used to read the theme and language.
  CompanionBinding({this.store});

  final SettingsStore? store;

  @override
  void dependencies() {
    Get.lazyPut<SettingsStore>(() => store ?? SettingsStore());
    Get.lazyPut<RaClient>(() => RaClient());
    Get.lazyPut<AppearanceService>(() => const AppearanceService());
    putCompanionController();
  }
}

/// Registers the companion's controller on top of the services it shares with
/// the screen it runs in. Also used to show the companion inside the setup app.
CompanionController putCompanionController() {
  if (!Get.isRegistered<DeviceStatsService>()) {
    Get.lazyPut<DeviceStatsService>(() => const DeviceStatsService());
  }
  if (!Get.isRegistered<EmulatorService>()) {
    Get.lazyPut<EmulatorService>(() => const EmulatorService());
  }
  return Get.put(CompanionController(
    store: Get.find(),
    client: Get.find(),
    appearance: Get.find(),
    deviceStats: Get.find(),
    emulators: Get.find(),
  ));
}
