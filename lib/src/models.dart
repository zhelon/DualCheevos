// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

/// Data models for the parts of the RetroAchievements Web API that DualCheevos uses.
///
/// The API returns PascalCase keys and is not always strict about types
/// (numbers can come back as strings, empty maps as empty lists), so parsing
/// here is deliberately forgiving.
library;

const String kRaMediaBase = 'https://media.retroachievements.org';

/// A user's avatar on RetroAchievements (public, no key needed).
String raUserPicUrl(String username) =>
    '$kRaMediaBase/UserPic/${Uri.encodeComponent(username)}.png';

int _asInt(Object? v) => v is int ? v : int.tryParse('${v ?? ''}') ?? 0;

String _asString(Object? v) => v == null ? '' : '$v';

/// RA timestamps look like "2022-08-23 22:56:38" and are in UTC.
DateTime? _asUtcDate(Object? v) {
  final s = _asString(v).trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse('${s.replaceFirst(' ', 'T')}Z');
}

/// What the user is doing, from `API_GetUserSummary.php`.
class UserPresence {
  const UserPresence({
    required this.user,
    required this.lastGameId,
    required this.richPresence,
    this.lastSeen,
  });

  factory UserPresence.fromJson(Map<String, dynamic> json) {
    final gameId = _asInt(json['LastGameID']);
    return UserPresence(
      user: _asString(json['User']),
      lastGameId: gameId > 0 ? gameId : null,
      richPresence: _asString(json['RichPresenceMsg']).trim(),
      lastSeen: _asUtcDate(json['RichPresenceMsgDate']),
    );
  }

  /// RetroAchievements has no "playing now" flag. While a game runs, the
  /// emulator pings RA every couple of minutes and each ping refreshes
  /// [lastSeen]. A ping within this window counts as playing.
  static const Duration activeWindow = Duration(minutes: 10);

  /// True if the emulator pinged RA within [activeWindow] of [now].
  bool isPlayingAt(DateTime now) {
    final seen = lastSeen;
    if (seen == null || lastGameId == null) return false;
    return now.toUtc().difference(seen) <= activeWindow;
  }

  final String user;

  /// The game the user last played with RetroAchievements enabled, if any.
  final int? lastGameId;

  /// Rich Presence text sent by the emulator, e.g. "Lives: 3 | World 1-2".
  final String richPresence;

  /// When the emulator last pinged RetroAchievements (UTC), if ever.
  final DateTime? lastSeen;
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

/// A game from the user's recently played list, from `API_GetUserRecentlyPlayedGames.php`.
class RecentGame {
  const RecentGame({
    required this.id,
    required this.title,
    required this.consoleName,
    required this.imageIcon,
    required this.lastPlayed,
    required this.numPossible,
    required this.numAchieved,
    required this.numAchievedHardcore,
  });

  /// The docs show both PascalCase and camelCase keys, so accept either.
  factory RecentGame.fromJson(Map<String, dynamic> json) {
    Object? v(String pascal) =>
        json[pascal] ?? json[pascal[0].toLowerCase() + pascal.substring(1)];
    return RecentGame(
      id: _asInt(v('GameID') ?? json['gameId']),
      title: _asString(v('Title')),
      consoleName: _asString(v('ConsoleName')),
      imageIcon: _asString(v('ImageIcon')),
      lastPlayed: _asUtcDate(v('LastPlayed')),
      numPossible: _asInt(v('NumPossibleAchievements')),
      numAchieved: _asInt(v('NumAchieved')),
      numAchievedHardcore: _asInt(v('NumAchievedHardcore')),
    );
  }

  final int id;
  final String title;
  final String consoleName;
  final String imageIcon;
  final DateTime? lastPlayed;
  final int numPossible;
  final int numAchieved;
  final int numAchievedHardcore;

  String? get iconUrl => imageIcon.isEmpty
      ? null
      : imageIcon.startsWith('http')
          ? imageIcon
          : '$kRaMediaBase$imageIcon';

  int achieved({required bool hardcore}) => hardcore ? numAchievedHardcore : numAchieved;

  /// RetroAchievements has no achievement set for this game (or this version of it).
  bool get hasAchievements => numPossible > 0;

  bool isMastered({required bool hardcore}) =>
      hasAchievements && achieved(hardcore: hardcore) >= numPossible;
}

/// A game and the user's progress in it, from `API_GetGameInfoAndUserProgress.php`.
class GameProgress {
  const GameProgress({
    required this.id,
    required this.title,
    required this.consoleName,
    required this.imageIcon,
    required this.achievements,
    this.consoleId = 0,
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
      consoleId: _asInt(json['ConsoleID']),
    );
  }

  final int id;
  final String title;
  final String consoleName;
  final String imageIcon;
  final List<Achievement> achievements;

  /// RetroAchievements system id (0 when unknown).
  final int consoleId;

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

/// One game of a system, from `API_GetGameList.php`.
class SystemGame {
  const SystemGame({
    required this.id,
    required this.title,
    this.numAchievements = 0,
    this.imageIcon = '',
  });

  /// The docs show both PascalCase and camelCase keys, so accept either.
  factory SystemGame.fromJson(Map<String, dynamic> json) => SystemGame(
    id: _asInt(json['ID'] ?? json['id']),
    title: _asString(json['Title'] ?? json['title']),
    numAchievements: _asInt(json['NumAchievements'] ?? json['numAchievements']),
    imageIcon: _asString(json['ImageIcon'] ?? json['imageIcon']),
  );

  final int id;
  final String title;
  final int numAchievements;
  final String imageIcon;

  String? get iconUrl => imageIcon.isEmpty
      ? null
      : imageIcon.startsWith('http')
          ? imageIcon
          : '$kRaMediaBase$imageIcon';
}

const String _subsetMarker = ' [Subset - ';

/// Subsets are separate RetroAchievements games named
/// "Base Title [Subset - Name]". Returns "Base Title" for a subset, or
/// [title] itself for a base game.
String subsetBaseTitle(String title) {
  final i = title.indexOf(_subsetMarker);
  return i < 0 ? title : title.substring(0, i);
}

/// "Name" for "Base Title [Subset - Name]", or null for a base game.
String? subsetName(String title) {
  final i = title.indexOf(_subsetMarker);
  if (i < 0) return null;
  var name = title.substring(i + _subsetMarker.length);
  if (name.endsWith(']')) name = name.substring(0, name.length - 1);
  name = name.trim();
  return name.isEmpty ? null : name;
}

/// The base game and its subsets among [games]: the base first, then the
/// subsets by name. Only sets with achievements count.
List<SystemGame> achievementSetsOf(String title, Iterable<SystemGame> games) {
  final base = subsetBaseTitle(title);
  final prefix = '$base$_subsetMarker';
  final sets = games
      .where((g) => g.numAchievements > 0 && (g.title == base || g.title.startsWith(prefix)))
      .toList()
    ..sort((a, b) {
      final an = subsetName(a.title), bn = subsetName(b.title);
      if (an == null) return bn == null ? a.id.compareTo(b.id) : -1;
      if (bn == null) return 1;
      return an.toLowerCase().compareTo(bn.toLowerCase());
    });
  return sets;
}

/// A RetroAchievements system, from `API_GetConsoleIDs.php`.
class RaConsole {
  const RaConsole({required this.id, required this.name});

  factory RaConsole.fromJson(Map<String, dynamic> json) => RaConsole(
    id: _asInt(json['ID'] ?? json['id']),
    name: _asString(json['Name'] ?? json['name']),
  );

  final int id;
  final String name;
}

const _accents = {
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ä': 'a',
  'ã': 'a',
  'å': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'ö': 'o',
  'õ': 'o',
  'ø': 'o',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ñ': 'n',
  'ç': 'c',
  'ý': 'y',
  'ÿ': 'y',
};

/// Lower case without accents, so "pokemon" finds "Pokémon".
String _fold(String text) =>
    text.toLowerCase().split('').map((c) => _accents[c] ?? c).join();

/// Games of a system whose title contains [query] (any case or accents),
/// without subsets (those are picked from the game itself), sorted by title.
List<SystemGame> searchGames(Iterable<SystemGame> games, String query) {
  final q = _fold(query.trim());
  return games
      .where(
        (g) =>
            subsetName(g.title) == null &&
            (q.isEmpty || _fold(g.title).contains(q)),
      )
      .toList()
    ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
}

/// A game the user picked by hand as the current one, and when.
class PinnedGame {
  const PinnedGame({required this.gameId, required this.pinnedAt});

  final int gameId;

  /// UTC. Activity RetroAchievements reports after this may be a new game.
  final DateTime pinnedAt;
}

/// Android packages of emulators that can log in to RetroAchievements.
const Map<String, String> kEmulatorPackages = {
  'org.ppsspp.ppsspp': 'PPSSPP',
  'org.ppsspp.ppssppgold': 'PPSSPP',
  'com.retroarch': 'RetroArch',
  'com.retroarch.aarch64': 'RetroArch',
  'com.retroarch.ra32': 'RetroArch',
  'com.github.stenzek.duckstation': 'DuckStation',
  'org.dolphinemu.dolphinemu': 'Dolphin',
  'com.flycast.emulator': 'Flycast',
  'xyz.aethersx2.android': 'AetherSX2',
};

/// Name of the first known emulator among [packages], or null.
String? emulatorAmong(Iterable<String> packages) {
  for (final p in packages) {
    final name = kEmulatorPackages[p];
    if (name != null) return name;
  }
  return null;
}
