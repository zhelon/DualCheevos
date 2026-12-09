// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:flutter/material.dart';

/// RetroAchievements-ish gold. The colour of anything earned.
const Color kGold = Color(0xFFE5B143);

/// Darker gold for the light theme: [kGold] on white is too low contrast for text.
const Color kGoldOnLight = Color(0xFF8A6100);

/// Body text: angular, easy to read at small sizes.
const String kBodyFont = 'ChakraPetch';

/// Pixel face. Only for numbers, percentages and section titles.
const String kPixelFont = 'Jersey10';

/// Jersey 10 is small for its point size; scale it to sit next to the body font.
const double _pixelScale = 1.35;

/// Corner radius for panels and buttons. Small on purpose: hardware, not bubbles.
const double kRadius = 4;

/// Colours the widgets need beyond the Material [ColorScheme].
@immutable
class GameColors extends ThemeExtension<GameColors> {
  const GameColors({
    required this.gold,
    required this.panel,
    required this.edge,
    required this.muted,
    required this.ember,
    required this.bannerBackground,
  });

  /// Earned things: unlocked points, the progress bar, the unlock banner.
  final Color gold;

  /// Background of panels (game header, sections, status bar).
  final Color panel;

  /// Panel borders and empty progress segments.
  final Color edge;

  /// Secondary text: console names, descriptions, locked points.
  final Color muted;

  /// Hardcore mode and missable achievements.
  final Color ember;

  /// Background of the "achievement unlocked" banner.
  final Color bannerBackground;

  static const dark = GameColors(
    gold: kGold,
    panel: Color(0xFF15131C),
    edge: Color(0xFF2A2736),
    muted: Color(0xFF8F8BA3),
    ember: Color(0xFFFF6B3D),
    bannerBackground: Color(0xFF1E1A10),
  );

  static const light = GameColors(
    gold: kGoldOnLight,
    panel: Color(0xFFFFFFFF),
    edge: Color(0xFFC9CCD8),
    muted: Color(0xFF5C5870),
    ember: Color(0xFFC8431A),
    bannerBackground: Color(0xFFFFF4D6),
  );

  static GameColors of(BuildContext context) => Theme.of(context).extension<GameColors>() ?? dark;

  @override
  GameColors copyWith({
    Color? gold,
    Color? panel,
    Color? edge,
    Color? muted,
    Color? ember,
    Color? bannerBackground,
  }) => GameColors(
    gold: gold ?? this.gold,
    panel: panel ?? this.panel,
    edge: edge ?? this.edge,
    muted: muted ?? this.muted,
    ember: ember ?? this.ember,
    bannerBackground: bannerBackground ?? this.bannerBackground,
  );

  @override
  GameColors lerp(GameColors? other, double t) {
    if (other == null) return this;
    return GameColors(
      gold: Color.lerp(gold, other.gold, t)!,
      panel: Color.lerp(panel, other.panel, t)!,
      edge: Color.lerp(edge, other.edge, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      ember: Color.lerp(ember, other.ember, t)!,
      bannerBackground: Color.lerp(bannerBackground, other.bannerBackground, t)!,
    );
  }
}

/// Pixel-font style for numbers and section titles, on top of [base].
TextStyle pixelStyle(TextStyle? base, {double? size, Color? color}) =>
    (base ?? const TextStyle()).copyWith(
      fontFamily: kPixelFont,
      fontSize: (size ?? base?.fontSize ?? 14) * _pixelScale,
      color: color,
      fontWeight: FontWeight.w400,
      height: 1.0,
      letterSpacing: 0.6,
    );

/// Gold on pure black (nice on OLED handhelds).
ThemeData buildDarkTheme() => _build(
  colors: GameColors.dark,
  scheme: ColorScheme.fromSeed(seedColor: kGold, brightness: Brightness.dark).copyWith(
    primary: kGold,
    onPrimary: Colors.black,
    surface: Colors.black,
    onSurface: const Color(0xFFEDEAF5),
    onSurfaceVariant: GameColors.dark.muted,
    outline: GameColors.dark.edge,
    outlineVariant: GameColors.dark.edge,
    surfaceContainerHighest: GameColors.dark.panel,
    secondaryContainer: const Color(0xFF2B2414),
    onSecondaryContainer: kGold,
    error: const Color(0xFFFF6B6B),
  ),
  background: Colors.black,
);

/// Light variant, same structure. Primary is darkened for contrast.
ThemeData buildLightTheme() => _build(
  colors: GameColors.light,
  scheme: ColorScheme.fromSeed(seedColor: kGold, brightness: Brightness.light).copyWith(
    primary: kGoldOnLight,
    onPrimary: Colors.white,
    surface: const Color(0xFFEEF0F5),
    onSurface: const Color(0xFF17151F),
    onSurfaceVariant: GameColors.light.muted,
    outline: GameColors.light.edge,
    outlineVariant: GameColors.light.edge,
    surfaceContainerHighest: const Color(0xFFE2E4EC),
    secondaryContainer: const Color(0xFFFFF1CC),
    onSecondaryContainer: kGoldOnLight,
  ),
  background: const Color(0xFFEEF0F5),
);

ThemeData _build({
  required GameColors colors,
  required ColorScheme scheme,
  required Color background,
}) {
  final base = ThemeData(colorScheme: scheme, fontFamily: kBodyFont);
  final text = base.textTheme;
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadius));
  const buttonText = TextStyle(fontFamily: kBodyFont, fontWeight: FontWeight.w600, fontSize: 15);

  return base.copyWith(
    scaffoldBackgroundColor: background,
    visualDensity: VisualDensity.compact,
    extensions: [colors],
    textTheme: text.copyWith(
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      bodySmall: text.bodySmall?.copyWith(color: colors.muted),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: pixelStyle(text.titleLarge, size: 26, color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      color: colors.panel,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadius),
        side: BorderSide(color: colors.edge, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: shape, textStyle: buttonText),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        textStyle: buttonText,
        side: BorderSide(color: colors.edge, width: 2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: shape, textStyle: buttonText),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kRadius),
        borderSide: BorderSide(color: colors.edge, width: 2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kRadius),
        borderSide: BorderSide(color: colors.edge, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kRadius),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStatePropertyAll(colors.edge),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadius),
        side: BorderSide(color: colors.edge, width: 2),
      ),
      titleTextStyle: pixelStyle(text.titleLarge, size: 22, color: scheme.onSurface),
    ),
    snackBarTheme: SnackBarThemeData(shape: shape, behavior: SnackBarBehavior.floating),
    dividerTheme: DividerThemeData(color: colors.edge, thickness: 2),
  );
}
