// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:dualcheevos/src/bindings.dart';
import 'package:dualcheevos/src/home_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'fakes/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(Get.reset);

  // The real binding: a wrong type in Get.find() only fails at runtime.
  // (CompanionBinding starts timers and theme changes on init, so it is
  // covered by running the app instead.)
  test('HomeBinding registers everything the setup screen needs', () {
    HomeBinding(store: FakeSettingsStore()).dependencies();
    expect(Get.isRegistered<HomeController>(), isTrue);
  });

}
