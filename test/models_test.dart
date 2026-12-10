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

    test('reads the last ping time as UTC', () {
      final p = UserPresence.fromJson({'LastGameID': 1, 'RichPresenceMsgDate': '2026-12-09 14:05:04'});
      expect(p.lastSeen, DateTime.utc(2026, 12, 9, 14, 5, 4));
      expect(UserPresence.fromJson({'LastGameID': 1}).lastSeen, isNull);
    });

    group('isPlayingAt', () {
      final seen = DateTime.utc(2026, 12, 9, 14, 0);
      UserPresence p({DateTime? lastSeen, int? game = 1}) =>
          UserPresence(user: 'P', lastGameId: game, richPresence: '', lastSeen: lastSeen);

      test('playing while the last ping is recent', () {
        expect(p(lastSeen: seen).isPlayingAt(seen.add(const Duration(minutes: 3))), isTrue);
        expect(p(lastSeen: seen).isPlayingAt(seen.add(UserPresence.activeWindow)), isTrue);
      });

      test('not playing once pings stop', () {
        expect(p(lastSeen: seen).isPlayingAt(seen.add(const Duration(minutes: 11))), isFalse);
      });

      test('compares in UTC whatever the local time zone', () {
        final localNow = seen.add(const Duration(minutes: 2)).toLocal();
        expect(p(lastSeen: seen).isPlayingAt(localNow), isTrue);
      });

      test('not playing without a ping time or a game', () {
        expect(p().isPlayingAt(seen), isFalse);
        expect(p(lastSeen: seen, game: null).isPlayingAt(seen), isFalse);
      });
    });
  });

  group('RecentGame', () {
    test('parses PascalCase keys', () {
      final g = RecentGame.fromJson({
        'GameID': 3537,
        'Title': 'God of War: Chains of Olympus',
        'ConsoleName': 'PlayStation Portable',
        'ImageIcon': '/Images/000001.png',
        'LastPlayed': '2026-12-08 22:10:00',
        'NumPossibleAchievements': 39,
        'NumAchieved': 9,
        'NumAchievedHardcore': '3',
      });
      expect(g.id, 3537);
      expect(g.consoleName, 'PlayStation Portable');
      expect(g.lastPlayed, DateTime.utc(2026, 12, 8, 22, 10));
      expect(g.achieved(hardcore: false), 9);
      expect(g.achieved(hardcore: true), 3);
      expect(g.iconUrl, 'https://media.retroachievements.org/Images/000001.png');
      expect(g.isMastered(hardcore: false), isFalse);
    });

    test('parses camelCase keys', () {
      final g = RecentGame.fromJson({
        'gameId': 19010,
        'title': 'Some Game',
        'consoleName': 'PlayStation 2',
        'numPossibleAchievements': 10,
        'numAchieved': 10,
        'numAchievedHardcore': 0,
      });
      expect(g.id, 19010);
      expect(g.title, 'Some Game');
      expect(g.isMastered(hardcore: false), isTrue);
      expect(g.isMastered(hardcore: true), isFalse);
    });

    test('a game without a set has no achievements', () {
      final g = RecentGame.fromJson({'GameID': 1, 'NumPossibleAchievements': 0});
      expect(g.hasAchievements, isFalse);
      expect(g.isMastered(hardcore: false), isFalse);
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

  test('search matches any case, skips subsets and sorts by title', () {
    const games = [
      SystemGame(id: 1, title: 'Pokemon Yellow Version', numAchievements: 1),
      SystemGame(
        id: 2,
        title: 'Pokemon Yellow Version [Subset - Shiny]',
        numAchievements: 1,
      ),
      SystemGame(id: 3, title: 'Pokemon Blue Version', numAchievements: 1),
      SystemGame(id: 4, title: 'Tetris', numAchievements: 1),
    ];
    expect(searchGames(games, ' POKEMON ').map((g) => g.id), [3, 1]);
    expect(searchGames(games, '').map((g) => g.id), [3, 1, 4]);
    const accented = [
      SystemGame(id: 9, title: 'Pokémon Yellow', numAchievements: 1),
    ];
    expect(searchGames(accented, 'pokemon').map((g) => g.id), [9]);
    expect(searchGames(accented, 'Pokémon').map((g) => g.id), [9]);
  });

  test('parses systems and names known emulators', () {
    final c = RaConsole.fromJson({'ID': 41, 'Name': 'PlayStation Portable'});
    expect((c.id, c.name), (41, 'PlayStation Portable'));
    expect(
      emulatorAmong(['com.android.launcher', 'org.ppsspp.ppsspp']),
      'PPSSPP',
    );
    expect(emulatorAmong(['com.android.launcher']), isNull);
  });

  group('Subsets', () {
    test('reads the base title and the subset name', () {
      expect(subsetBaseTitle('Pokemon Yellow [Subset - Shiny]'), 'Pokemon Yellow');
      expect(subsetBaseTitle('Pokemon Yellow'), 'Pokemon Yellow');
      expect(subsetName('Pokemon Yellow [Subset - Shiny]'), 'Shiny');
      expect(subsetName('Pokemon Yellow'), isNull);
    });

    test('lists the base set first, then its subsets by name', () {
      const games = [
        SystemGame(id: 3, title: 'Zelda [Subset - Speedrun]', numAchievements: 5),
        SystemGame(id: 1, title: 'Zelda', numAchievements: 40),
        SystemGame(id: 2, title: 'Zelda [Subset - Bonus]', numAchievements: 9),
        SystemGame(id: 4, title: 'Zelda II', numAchievements: 30),
        SystemGame(id: 5, title: 'Zelda [Subset - Empty]'),
      ];
      expect(achievementSetsOf('Zelda', games).map((g) => g.id), [1, 2, 3]);
      expect(achievementSetsOf('Zelda [Subset - Bonus]', games).map((g) => g.id), [1, 2, 3]);
    });

    test('parses the system id of a game and system game lists', () {
      expect(GameProgress.fromJson({'ID': 1, 'ConsoleID': '4'}).consoleId, 4);
      final g = SystemGame.fromJson({'ID': 2, 'Title': 'Zelda', 'NumAchievements': 40});
      expect((g.id, g.title, g.numAchievements), (2, 'Zelda', 40));
      expect(g.iconUrl, isNull);
      final withIcon = SystemGame.fromJson({'ID': 3, 'Title': 'Mario', 'ImageIcon': '/Images/000001.png'});
      expect(withIcon.iconUrl, 'https://media.retroachievements.org/Images/000001.png');
    });
  });
}
