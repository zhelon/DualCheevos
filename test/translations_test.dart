// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:dualcheevos/src/settings_store.dart';
import 'package:dualcheevos/src/translations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _placeholder = RegExp(r'@\w+');

void main() {
  test('English and Spanish have the same keys', () {
    expect(AppTranslations.es.keys.toSet(), AppTranslations.en.keys.toSet());
  });

  test('English and Spanish use the same placeholders', () {
    for (final key in AppTranslations.en.keys) {
      Set<String> params(String text) => _placeholder.allMatches(text).map((m) => m[0]!).toSet();
      expect(params(AppTranslations.es[key]!), params(AppTranslations.en[key]!), reason: key);
    }
  });

  test('system language follows the device, English by default', () {
    expect(localeFor(AppLanguage.system, deviceLocale: const Locale('es', 'CL')), kSpanish);
    expect(localeFor(AppLanguage.system, deviceLocale: const Locale('fr')), kEnglish);
    expect(localeFor(AppLanguage.en, deviceLocale: const Locale('es')), kEnglish);
    expect(localeFor(AppLanguage.es), kSpanish);
  });
}
