// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)
//
// DualCheevos — an unofficial RetroAchievements companion for the second
// screen of dual-screen Android handhelds (AYN Thor, AYANEO Pocket DS, …).
// https://github.com/zhelon/DualCheevos

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';

import 'src/app_theme.dart';
import 'src/bindings.dart';
import 'src/companion_view.dart';
import 'src/home_view.dart';
import 'src/links.dart';
import 'src/settings_store.dart';
import 'src/translations.dart';

/// The bundled fonts are OFL: list them with the other open source licences.
void _registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in const [
      ('Chakra Petch', 'OFL-ChakraPetch.txt'),
      ('Jersey 10', 'OFL-Jersey10.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([name], await rootBundle.loadString('assets/fonts/$file'));
    }
  });
}

/// Setup screen. Runs in MainActivity.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _registerFontLicenses();
  // Read theme and language before the first frame, so the app doesn't flash
  // the default ones.
  final store = SettingsStore();
  final settings = await store.load();
  runApp(DualCheevosApp(settings: settings, binding: HomeBinding(store: store)));
}

/// Companion screen. Runs in CompanionActivity, on the second display.
///
/// This is a separate Flutter engine (and isolate) from [main]: it gets its own
/// GetX container, so controllers are never shared between the two screens.
@pragma('vm:entry-point')
Future<void> companionMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  _registerFontLicenses();
  final store = SettingsStore();
  final settings = await store.load();
  runApp(CompanionApp(settings: settings, binding: CompanionBinding(store: store)));
}

class DualCheevosApp extends StatelessWidget {
  /// [binding] can be replaced in tests to register fakes.
  DualCheevosApp({super.key, this.settings = const AppSettings(), Bindings? binding})
      : binding = binding ?? HomeBinding();

  /// Saved settings at startup (theme and language).
  final AppSettings settings;
  final Bindings binding;

  @override
  Widget build(BuildContext context) => _app(
        title: kAppName,
        settings: settings,
        binding: binding,
        home: const HomeView(),
      );
}

class CompanionApp extends StatelessWidget {
  /// [binding] can be replaced in tests to register fakes.
  CompanionApp({super.key, this.settings = const AppSettings(), Bindings? binding})
      : binding = binding ?? CompanionBinding();

  /// Saved settings at startup (theme and language).
  final AppSettings settings;
  final Bindings binding;

  @override
  Widget build(BuildContext context) => _app(
        title: '$kAppName Companion',
        settings: settings,
        binding: binding,
        home: const CompanionView(),
      );
}

GetMaterialApp _app({
  required String title,
  required AppSettings settings,
  required Bindings binding,
  required Widget home,
}) =>
    GetMaterialApp(
      title: title,
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: settings.themeMode,
      translations: AppTranslations(),
      locale: localeFor(settings.language),
      fallbackLocale: kEnglish,
      supportedLocales: kSupportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      initialBinding: binding,
      home: home,
    );
