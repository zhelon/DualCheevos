// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)
//
// DualCheevos — an unofficial RetroAchievements companion for the second
// screen of dual-screen Android handhelds (AYN Thor, AYANEO Pocket DS, …).
// https://github.com/zhelon/DualCheevos

import 'package:material_ui/material_ui.dart';

import 'src/app_theme.dart';
import 'src/companion_screen.dart';
import 'src/home_screen.dart';
import 'src/links.dart';

/// Setup screen. Runs in MainActivity.
void main() => runApp(const DualCheevosApp());

/// Companion screen. Runs in CompanionActivity, on the second display.
@pragma('vm:entry-point')
void companionMain() => runApp(const CompanionApp());

class DualCheevosApp extends StatelessWidget {
  const DualCheevosApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: kAppName,
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: const HomeScreen(),
      );
}

class CompanionApp extends StatelessWidget {
  const CompanionApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '$kAppName Companion',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: const CompanionScreen(),
      );
}
