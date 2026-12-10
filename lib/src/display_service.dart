// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:flutter/services.dart';

class DisplayInfo {
  const DisplayInfo({
    required this.id,
    required this.name,
    required this.isDefault,
    required this.width,
    required this.height,
  });

  factory DisplayInfo.fromMap(Map<Object?, Object?> m) => DisplayInfo(
        id: (m['id'] as num?)?.toInt() ?? 0,
        name: (m['name'] as String?) ?? 'Display',
        isDefault: (m['isDefault'] as bool?) ?? false,
        width: (m['width'] as num?)?.toInt() ?? 0,
        height: (m['height'] as num?)?.toInt() ?? 0,
      );

  final int id;
  final String name;
  final bool isDefault;
  final int width;
  final int height;

  String get size => '$width×$height';
}

/// Talks to DisplayChannel.kt on the Android side.
class DisplayService {
  const DisplayService();

  static const _channel = MethodChannel('dualcheevos/displays');

  Future<List<DisplayInfo>> listDisplays() async {
    final raw = await _channel.invokeListMethod<Object?>('listDisplays') ?? const [];
    return raw.whereType<Map<Object?, Object?>>().map(DisplayInfo.fromMap).toList();
  }

  Future<int?> currentDisplayId() => _channel.invokeMethod<int>('currentDisplayId');

  /// Opens the companion on [displayId]. Returns the display Android actually
  /// put it on (it can differ on some devices), or null if unknown.
  Future<int?> launchCompanion(int displayId) =>
      _channel.invokeMethod<int>('launchCompanion', {'displayId': displayId});

  Future<void> closeCompanion() => _channel.invokeMethod<void>('closeCompanion');

  /// Whether the companion is running (on any display).
  Future<bool> isCompanionOpen() async =>
      await _channel.invokeMethod<bool>('isCompanionOpen') ?? false;

  /// Calls [onChanged] when the companion opens or closes, even when it is
  /// closed from the other screen. Only for the setup screen.
  void listenCompanion(void Function(bool open) onChanged) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'companionChanged') {
        final args = call.arguments;
        onChanged(args is Map && args['open'] == true);
      }
    });
  }

  /// Picks the screen for the companion: the saved one if it still exists,
  /// otherwise the first non-default display (the bottom screen on the AYN Thor),
  /// otherwise the main display.
  static DisplayInfo? pickDefault(List<DisplayInfo> displays, int? savedId) {
    if (displays.isEmpty) return null;
    for (final d in displays) {
      if (d.id == savedId) return d;
    }
    for (final d in displays) {
      if (!d.isDefault) return d;
    }
    return displays.first;
  }
}
