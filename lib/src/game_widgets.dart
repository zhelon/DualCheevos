// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Progress as a row of blocks, like an XP or health bar.
class SegmentedMeter extends StatelessWidget {
  const SegmentedMeter({
    super.key,
    required this.value,
    this.segments = 20,
    this.height = 10,
    this.gap = 2,
  });

  /// 0..1.
  final double value;
  final int segments;
  final double height;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    // Round up so any progress lights at least one block; full only when complete.
    final lit = v <= 0 ? 0 : (v >= 1 ? segments : (v * segments).ceil().clamp(1, segments - 1));
    return Semantics(
      value: '${(v * 100).round()}%',
      child: SizedBox(
        height: height,
        child: Row(
          // Stretch: the blocks have no child, so they need the height from here.
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < segments; i++) ...[
              if (i > 0) SizedBox(width: gap),
              Expanded(child: ColoredBox(color: i < lit ? colors.gold : colors.edge)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bordered text box, like the dialogue box of an RPG. Used for Rich Presence:
/// it is the game talking.
class DialogBox extends StatelessWidget {
  const DialogBox({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        border: Border.all(color: colors.edge, width: 2),
        borderRadius: BorderRadius.circular(kRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3, right: 8),
            child: Icon(Icons.play_arrow, size: 14, color: colors.gold),
          ),
          Expanded(
            child: Text(
              text,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// Square frame for a badge or game icon: gold when earned, plain otherwise.
class BadgeFrame extends StatelessWidget {
  const BadgeFrame({super.key, required this.child, required this.earned, this.size = 48});

  final Widget child;
  final bool earned;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        border: Border.all(color: earned ? colors.gold : colors.edge, width: 2),
        borderRadius: BorderRadius.circular(kRadius),
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(kRadius - 2), child: child),
    );
  }
}

/// Points as a coin and a pixel number. Gold when earned.
class PointsCoin extends StatelessWidget {
  const PointsCoin({super.key, required this.points, required this.earned});

  final int points;
  final bool earned;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final color = earned ? colors.gold : colors.muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.toll, size: 16, color: color),
        const SizedBox(width: 4),
        Text('$points', style: pixelStyle(null, size: 16, color: color)),
      ],
    );
  }
}

/// One tab of a [GameTabs] row.
class GameTab<T> {
  const GameTab({required this.value, required this.label, this.count, this.icon});

  final T value;
  final String label;

  /// Shown next to the label, e.g. how many achievements are in this filter.
  final int? count;
  final IconData? icon;
}

/// Flat tabs with a gold bar under the selected one. Replaces the pill-shaped
/// SegmentedButton, which looks like a settings screen.
class GameTabs<T> extends StatelessWidget {
  const GameTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelected,
  });

  final List<GameTab<T>> tabs;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.edge, width: 2)),
      ),
      child: Row(
        children: [
          for (final tab in tabs)
            Expanded(
              child: _TabButton(
                tab: tab,
                selected: tab.value == selected,
                onTap: () => onSelected(tab.value),
                gold: colors.gold,
                muted: colors.muted,
                textColor: theme.colorScheme.onSurface,
              ),
            ),
        ],
      ),
    );
  }
}

class _TabButton<T> extends StatelessWidget {
  const _TabButton({
    required this.tab,
    required this.selected,
    required this.onTap,
    required this.gold,
    required this.muted,
    required this.textColor,
  });

  final GameTab<T> tab;
  final bool selected;
  final VoidCallback onTap;
  final Color gold;
  final Color muted;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final color = selected ? textColor : muted;
    final count = tab.count;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: selected ? gold : Colors.transparent, width: 3),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (tab.icon != null) ...[
                Icon(tab.icon, size: 18, color: selected ? gold : muted),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  tab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: kBodyFont,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: color,
                  ),
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 6),
                Text('$count', style: pixelStyle(null, size: 15, color: selected ? gold : muted)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Title of a setup-screen section, in the pixel face, with an icon.
class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    return Row(
      children: [
        Icon(icon, size: 20, color: colors.gold),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: pixelStyle(
              Theme.of(context).textTheme.titleMedium,
              size: 20,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

/// The app icon (two stacked screens, trophy on the lower one), drawn in
/// Flutter so it matches `android/app/src/main/res/drawable/ic_launcher.xml`.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'DualCheevos',
    image: true,
    child: SizedBox.square(dimension: size, child: const CustomPaint(painter: _LogoPainter())),
  );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Same 108x108 viewport as the launcher vector, scaled to fit.
    canvas.scale(size.width / 108, size.height / 108);
    final bg = Paint()..color = const Color(0xFF111111);
    final screen = Paint()..color = const Color(0xFF3A3A3A);
    final gold = Paint()..color = kGold;

    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 108, 108), const Radius.circular(16)),
      bg,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(20, 18, 68, 34), const Radius.circular(4)),
      screen,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(26, 58, 56, 32), const Radius.circular(4)),
      screen,
    );
    // Trophy: cup, stem, base.
    final cup = Path()
      ..moveTo(46, 62)
      ..lineTo(62, 62)
      ..lineTo(62, 70)
      ..arcToPoint(const Offset(46, 70), radius: const Radius.circular(8))
      ..close();
    canvas.drawPath(cup, gold);
    canvas.drawRect(const Rect.fromLTWH(52.5, 77, 3, 4), gold);
    canvas.drawRect(const Rect.fromLTWH(48, 81, 12, 3), gold);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
