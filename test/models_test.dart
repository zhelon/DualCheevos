// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:dualcheevos/src/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UserPresence', () {
    test('parses LastGameID and Rich Presence', () {
      final p = UserPresence.fromJson({
        'User': 'Player',
        'LastGameID': 14402,
        'RichPresenceMsg': ' Racing on track 2 ',
      });
      expect(p.user, 'Player');
      expect(p.lastGameId, 14402);
      expect(p.richPresence, 'Racing on track 2');
    });

    test('treats missing or zero game id as no game', () {
      expect(UserPresence.fromJson({'LastGameID': 0}).lastGameId, isNull);
      expect(UserPresence.fromJson({}).lastGameId, isNull);
      expect(UserPresence.fromJson({'LastGameID': '42'}).lastGameId, 42);
    });
  });

  group('GameProgress', () {
    final json = <String, dynamic>{
      'ID': 14402,
      'Title': 'Dragster',
      'ConsoleName': 'Atari 2600',
      'ImageIcon': '/Images/026368.png',
      'Achievements': {
        '2': {
          'ID': 2,
          'Title': 'Second',
          'Description': 'Softcore only',
          'Points': 5,
          'BadgeName': '00002',
          'DisplayOrder': 1,
          'DateEarned': '2022-08-23 22:56:38',
        },
        '1': {
          'ID': 1,
          'Title': 'First',
          'Description': 'Hardcore unlock',
          'Points': 10,
          'BadgeName': '00001',
          'DisplayOrder': 0,
          'type': 'missable',
          'DateEarned': '2022-08-23 22:56:38',
          'DateEarnedHardcore': '2022-08-23 22:56:38',
        },
        '3': {
          'ID': 3,
          'Title': 'Third',
          'Description': 'Locked',
          'Points': 25,
          'BadgeName': '00003',
          'DisplayOrder': 2,
          'type': 'win_condition',
        },
      },
    };

    test('sorts achievements by display order', () {
      final g = GameProgress.fromJson(json);
      expect(g.achievements.map((a) => a.id), [1, 2, 3]);
      expect(g.achievements.first.type, AchievementType.missable);
      expect(g.achievements.last.type, AchievementType.winCondition);
    });

    test('counts unlocks per mode', () {
      final g = GameProgress.fromJson(json);
      expect(g.totalPoints, 40);
      expect(g.unlockedCount(hardcore: false), 2);
      expect(g.unlockedPoints(hardcore: false), 15);
      expect(g.unlockedCount(hardcore: true), 1);
      expect(g.unlockedIds(hardcore: true), {1});
    });

    test('builds media URLs', () {
      final g = GameProgress.fromJson(json);
      expect(g.iconUrl, 'https://media.retroachievements.org/Images/026368.png');
      expect(g.achievements.first.badgeUrl,
          'https://media.retroachievements.org/Badge/00001.png');
      expect(g.achievements.last.lockedBadgeUrl,
          'https://media.retroachievements.org/Badge/00003_lock.png');
    });

    test('parses dates as UTC', () {
      final a = GameProgress.fromJson(json).achievements.first;
      expect(a.earnedAt, DateTime.utc(2022, 8, 23, 22, 56, 38));
    });

    test('accepts an empty achievements list', () {
      final g = GameProgress.fromJson({'ID': 1, 'Title': 'Empty', 'Achievements': []});
      expect(g.achievements, isEmpty);
      expect(g.unlockedCount(hardcore: false), 0);
    });
  });
}
