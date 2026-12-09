// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:material_ui/material_ui.dart';

/// RetroAchievements-ish gold on pure black (nice on OLED handhelds).
const Color kGold = Color(0xFFE5B143);

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: kGold,
    brightness: Brightness.dark,
  ).copyWith(primary: kGold, surface: Colors.black);

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.black,
    visualDensity: VisualDensity.compact,
  );
}
