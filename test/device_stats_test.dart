// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:dualcheevos/src/device_stats_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// What DeviceStatsChannel.kt sends: same keys and value types (Kotlin Int
/// arrives as int, Double as double). Keep in sync with `read()` there.
const _fromKotlin = <Object?, Object?>{
  'batteryLevel': 76,
  'charging': true,
  'batteryTempC': 34.5,
  'cpuTempC': 52.0,
  'cpuFreqMhz': 2400,
  'gpuFreqMhz': 680,
  'gpuBusy': 45,
  'ramUsedMb': 5120,
  'ramTotalMb': 12288,
  'thermalStatus': 1,
};

void main() {
  group('DeviceStats.fromMap', () {
    test('reads every value the Android side sends', () {
      final s = DeviceStats.fromMap(_fromKotlin);
      expect(s.batteryLevel, 76);
      expect(s.charging, isTrue);
      expect(s.batteryTempC, 34.5);
      expect(s.cpuTempC, 52.0);
      expect(s.cpuFreqMhz, 2400);
      expect(s.gpuFreqMhz, 680);
      expect(s.gpuBusy, 45);
      expect(s.ramUsedMb, 5120);
      expect(s.ramTotalMb, 12288);
      expect(s.thermalStatus, 1);
    });

    test('missing values stay null (the device does not expose them)', () {
      final s = DeviceStats.fromMap(const {'batteryLevel': 50});
      expect(s.batteryLevel, 50);
      expect(s.charging, isFalse);
      expect(s.cpuTempC, isNull);
      expect(s.cpuFreqMhz, isNull);
      expect(s.gpuFreqMhz, isNull);
      expect(s.ramTotalMb, isNull);
      expect(s.thermalStatus, isNull);
    });

    test('accepts ints for decimals and decimals for ints', () {
      final s = DeviceStats.fromMap(const {'cpuTempC': 60, 'cpuFreqMhz': 1804.8});
      expect(s.cpuTempC, 60.0);
      expect(s.cpuFreqMhz, 1804);
    });
  });

  group('isThrottling', () {
    // PowerManager.THERMAL_STATUS_*: 0 none, 1 light, 2 moderate, 3 severe...
    test('from moderate (2) up', () {
      expect(const DeviceStats(thermalStatus: 1).isThrottling, isFalse);
      expect(const DeviceStats(thermalStatus: 2).isThrottling, isTrue);
      expect(const DeviceStats(thermalStatus: 6).isThrottling, isTrue);
    });

    test('not throttling when unknown', () {
      expect(const DeviceStats().isThrottling, isFalse);
    });
  });
}
