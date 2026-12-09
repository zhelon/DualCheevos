// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:flutter/services.dart';

/// A snapshot of the device's status. Any value can be null: the device may
/// not let normal apps read it.
class DeviceStats {
  const DeviceStats({
    this.batteryLevel,
    this.charging = false,
    this.batteryTempC,
    this.cpuTempC,
    this.cpuFreqMhz,
    this.gpuFreqMhz,
    this.gpuBusy,
    this.ramUsedMb,
    this.ramTotalMb,
    this.thermalStatus,
  });

  factory DeviceStats.fromMap(Map<Object?, Object?> m) {
    int? i(String k) => (m[k] as num?)?.toInt();
    double? d(String k) => (m[k] as num?)?.toDouble();
    return DeviceStats(
      batteryLevel: i('batteryLevel'),
      charging: m['charging'] == true,
      batteryTempC: d('batteryTempC'),
      cpuTempC: d('cpuTempC'),
      cpuFreqMhz: i('cpuFreqMhz'),
      gpuFreqMhz: i('gpuFreqMhz'),
      gpuBusy: i('gpuBusy'),
      ramUsedMb: i('ramUsedMb'),
      ramTotalMb: i('ramTotalMb'),
      thermalStatus: i('thermalStatus'),
    );
  }

  final int? batteryLevel;
  final bool charging;
  final double? batteryTempC;
  final double? cpuTempC;
  final int? cpuFreqMhz;
  final int? gpuFreqMhz;
  final int? gpuBusy;
  final int? ramUsedMb;
  final int? ramTotalMb;

  /// Android's PowerManager.THERMAL_STATUS_* (0 none … 6 shutdown).
  final int? thermalStatus;

  /// Android says the device is hot enough to slow down (moderate or worse).
  bool get isThrottling => (thermalStatus ?? 0) >= 2;
}

/// Talks to DeviceStatsChannel.kt on the Android side.
class DeviceStatsService {
  const DeviceStatsService();

  static const _channel = MethodChannel('dualcheevos/stats');

  /// Null when not on Android or the channel fails.
  Future<DeviceStats?> read() async {
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>('read');
      return raw == null ? null : DeviceStats.fromMap(raw);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
