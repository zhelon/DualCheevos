// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:get/get.dart';

import 'settings_store.dart';
import 'translations.dart';

/// Applies the theme and language from [AppSettings] to the running app.
///
/// Each screen has its own engine, so each one applies the settings itself:
/// the setup screen when the user changes them, the companion when it reloads
/// the settings from disk.
class AppearanceService {
  const AppearanceService();

  Future<void> apply(AppSettings s) async {
    if (Get.rootController.themeMode != s.themeMode) {
      Get.changeThemeMode(s.themeMode);
    }
    final locale = localeFor(s.language);
    if (Get.locale != locale) {
      await Get.updateLocale(locale);
    }
  }
}
