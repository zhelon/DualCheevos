// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:flutter/services.dart';

import 'models.dart';

/// Which emulator is open, from Android's usage access (AppsChannel.kt).
///
/// Android only says which app is on screen, not which game it runs, so this
/// is used to explain why RetroAchievements reports nothing.
class EmulatorService {
  const EmulatorService();

  static const _channel = MethodChannel('dualcheevos/apps');

  /// The user allowed usage access for DualCheevos in Android's settings.
  Future<bool> hasAccess() async {
    try {
      return await _channel.invokeMethod<bool>('hasAccess') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Opens Android's usage access settings.
  Future<void> openAccessSettings() async {
    try {
      await _channel.invokeMethod<void>('openAccessSettings');
    } on PlatformException {
      // Nothing to do: the settings screen is not there on this device.
    } on MissingPluginException {
      // Not on Android.
    }
  }

  /// Name of a known emulator that is on screen, or null (none, or no access).
  Future<String?> openEmulator() async {
    try {
      final apps = await _channel.invokeListMethod<String>('visibleApps');
      return apps == null ? null : emulatorAmong(apps);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
