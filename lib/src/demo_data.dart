// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:get/get.dart';

import 'models.dart';

/// Sample game for the companion's demo mode, so the achievement list can be
/// tried without playing anything. Built when the demo starts, in the current
/// language. Nothing here is sent to or read from RetroAchievements.
const int kDemoGameId = -1;

/// The achievement that gets "unlocked" a few seconds into the demo.
const int kDemoUnlockId = 3;

GameProgress demoGame({bool unlockDemoAchievement = false}) {
  final earned = DateTime.utc(2026, 1, 1);
  Achievement a(
    int id,
    int points, {
    bool unlocked = false,
    AchievementType type = AchievementType.normal,
  }) =>
      Achievement(
        id: id,
        title: 'demo_a${id}_title'.tr,
        description: 'demo_a${id}_desc'.tr,
        points: points,
        badgeName: '',
        displayOrder: id,
        type: type,
        earnedAt: unlocked ? earned : null,
        earnedHardcoreAt: unlocked ? earned : null,
      );

  return GameProgress(
    id: kDemoGameId,
    title: 'demo_game_title'.tr,
    consoleName: 'demo_console'.tr,
    imageIcon: '',
    achievements: [
      a(1, 5, unlocked: true),
      a(2, 10, unlocked: true, type: AchievementType.progression),
      a(3, 10, unlocked: unlockDemoAchievement),
      a(4, 25, type: AchievementType.missable),
      a(5, 10),
      a(6, 50, type: AchievementType.winCondition),
    ],
  );
}
