// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

/// Data models for the parts of the RetroAchievements Web API that DualCheevos uses.
///
/// The API returns PascalCase keys and is not always strict about types
/// (numbers can come back as strings, empty maps as empty lists), so parsing
/// here is deliberately forgiving.
library;

const String kRaMediaBase = 'https://media.retroachievements.org';

int _asInt(Object? v) => v is int ? v : int.tryParse('${v ?? ''}') ?? 0;

String _asString(Object? v) => v == null ? '' : '$v';

/// RA timestamps look like "2022-08-23 22:56:38" and are in UTC.
DateTime? _asUtcDate(Object? v) {
  final s = _asString(v).trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse('${s.replaceFirst(' ', 'T')}Z');
}

/// What the user is doing right now, from `API_GetUserProfile.php`.
class UserPresence {
  const UserPresence({
    required this.user,
    required this.lastGameId,
    required this.richPresence,
  });

  factory UserPresence.fromJson(Map<String, dynamic> json) {
    final gameId = _asInt(json['LastGameID']);
    return UserPresence(
      user: _asString(json['User']),
      lastGameId: gameId > 0 ? gameId : null,
      richPresence: _asString(json['RichPresenceMsg']).trim(),
    );
  }

  final String user;

  /// The game the user last played with RetroAchievements enabled, if any.
  final int? lastGameId;

  /// Rich Presence text sent by the emulator, e.g. "Lives: 3 | World 1-2".
  final String richPresence;
}

/// Achievement categories that RA exposes in the `type` field.
enum AchievementType { normal, progression, winCondition, missable }

AchievementType _parseType(Object? v) {
  switch (_asString(v)) {
    case 'progression':
      return AchievementType.progression;
    case 'win_condition':
      return AchievementType.winCondition;
    case 'missable':
      return AchievementType.missable;
    default:
      return AchievementType.normal;
  }
}

class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.points,
    required this.badgeName,
    required this.displayOrder,
    required this.type,
    this.earnedAt,
    this.earnedHardcoreAt,
  });

  factory Achievement.fromJson(Map<String, dynamic> json) => Achievement(
        id: _asInt(json['ID']),
        title: _asString(json['Title']),
        description: _asString(json['Description']),
        points: _asInt(json['Points']),
        badgeName: _asString(json['BadgeName']),
        displayOrder: _asInt(json['DisplayOrder']),
        type: _parseType(json['type']),
        earnedAt: _asUtcDate(json['DateEarned']),
        earnedHardcoreAt: _asUtcDate(json['DateEarnedHardcore']),
      );

  final int id;
  final String title;
  final String description;
  final int points;
  final String badgeName;
  final int displayOrder;
  final AchievementType type;
  final DateTime? earnedAt;
  final DateTime? earnedHardcoreAt;

  /// In hardcore mode only hardcore unlocks count; in softcore any unlock counts.
  bool isUnlocked({required bool hardcore}) =>
      hardcore ? earnedHardcoreAt != null : (earnedAt != null || earnedHardcoreAt != null);

  DateTime? unlockedAt({required bool hardcore}) =>
      hardcore ? earnedHardcoreAt : (earnedHardcoreAt ?? earnedAt);

  String get badgeUrl => '$kRaMediaBase/Badge/$badgeName.png';
  String get lockedBadgeUrl => '$kRaMediaBase/Badge/${badgeName}_lock.png';
}

/// A game and the user's progress in it, from `API_GetGameInfoAndUserProgress.php`.
class GameProgress {
  const GameProgress({
    required this.id,
    required this.title,
    required this.consoleName,
    required this.imageIcon,
    required this.achievements,
  });

  factory GameProgress.fromJson(Map<String, dynamic> json) {
    final raw = json['Achievements'];
    // PHP serialises an empty map as [], so accept both shapes.
    final Iterable<Object?> entries = raw is Map
        ? raw.values
        : raw is List
            ? raw
            : const <Object?>[];
    final achievements = entries
        .whereType<Map<String, dynamic>>()
        .map(Achievement.fromJson)
        .toList()
      ..sort((a, b) {
        final byOrder = a.displayOrder.compareTo(b.displayOrder);
        return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
      });

    return GameProgress(
      id: _asInt(json['ID']),
      title: _asString(json['Title']),
      consoleName: _asString(json['ConsoleName']),
      imageIcon: _asString(json['ImageIcon']),
      achievements: achievements,
    );
  }

  final int id;
  final String title;
  final String consoleName;
  final String imageIcon;
  final List<Achievement> achievements;

  String? get iconUrl => imageIcon.isEmpty
      ? null
      : imageIcon.startsWith('http')
          ? imageIcon
          : '$kRaMediaBase$imageIcon';

  int get totalPoints => achievements.fold(0, (sum, a) => sum + a.points);

  int unlockedCount({required bool hardcore}) =>
      achievements.where((a) => a.isUnlocked(hardcore: hardcore)).length;

  int unlockedPoints({required bool hardcore}) => achievements
      .where((a) => a.isUnlocked(hardcore: hardcore))
      .fold(0, (sum, a) => sum + a.points);

  Set<int> unlockedIds({required bool hardcore}) => achievements
      .where((a) => a.isUnlocked(hardcore: hardcore))
      .map((a) => a.id)
      .toSet();
}
