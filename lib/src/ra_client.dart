// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'links.dart';
import 'models.dart';
import 'translations.dart';

class RaApiException implements Exception {
  const RaApiException(this.message, {this.statusCode});

  /// Translation key (see `translations.dart`). Use [text] to show it.
  final String message;
  final int? statusCode;

  /// The message, ready to translate when it is shown.
  TrText get text => TrText(message, {if (statusCode != null) 'code': '$statusCode'});

  bool get isAuthError => statusCode == 401 || statusCode == 403;

  @override
  String toString() => message;
}

/// Minimal client for the RetroAchievements Web API.
///
/// Docs: https://api-docs.retroachievements.org
/// Every user brings their own Web API key (retroachievements.org → Settings → Keys).
///
/// One instance per Flutter engine (registered in the GetX bindings). The
/// credentials are passed on every call, because the user can change them at
/// any time from the setup screen.
class RaClient {
  RaClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  static const String _base = 'https://retroachievements.org/API/';

  final http.Client _http;

  /// GET returning a JSON object.
  Future<Map<String, dynamic>> _get(
    String endpoint,
    String apiKey,
    Map<String, String> params,
  ) async {
    final body = await _getJson(endpoint, apiKey, params);
    if (body is! Map<String, dynamic>) {
      throw const RaApiException('error_response');
    }
    return body;
  }

  /// GET returning any JSON value (some endpoints return a list).
  Future<Object?> _getJson(
    String endpoint,
    String apiKey,
    Map<String, String> params,
  ) async {
    final uri = Uri.parse('$_base$endpoint').replace(
      queryParameters: <String, String>{...params, 'y': apiKey},
    );

    final http.Response res;
    try {
      res = await _http
          .get(uri, headers: const {'User-Agent': kUserAgent})
          .timeout(const Duration(seconds: 15));
    } on Exception {
      throw const RaApiException('error_network');
    }

    if (res.statusCode == 401 || res.statusCode == 403) {
      throw RaApiException('error_auth', statusCode: res.statusCode);
    }
    if (res.statusCode == 429) {
      throw RaApiException('error_rate_limit', statusCode: res.statusCode);
    }
    if (res.statusCode != 200) {
      throw RaApiException('error_http', statusCode: res.statusCode);
    }

    final Object? body;
    try {
      body = jsonDecode(res.body);
    } on FormatException {
      throw const RaApiException('error_response');
    }
    return body;
  }

  /// Last game played, Rich Presence and when the emulator last pinged, for
  /// [username]. The summary (not the profile) is the endpoint with that time;
  /// g=0 and a=0 skip the recent games and achievements it can also return.
  Future<UserPresence> getPresence({required String username, required String apiKey}) async =>
      UserPresence.fromJson(
        await _get('API_GetUserSummary.php', apiKey, {'u': username, 'g': '0', 'a': '0'}),
      );

  /// Game info plus which achievements [username] has unlocked.
  Future<GameProgress> getGameProgress(
    int gameId, {
    required String username,
    required String apiKey,
  }) async =>
      GameProgress.fromJson(
        await _get('API_GetGameInfoAndUserProgress.php', apiKey, {'u': username, 'g': '$gameId'}),
      );

  /// Games [username] has played, most recent first (at most [count], max 50).
  Future<List<RecentGame>> getRecentlyPlayedGames({
    required String username,
    required String apiKey,
    int count = 50,
  }) async {
    final body = await _getJson(
      'API_GetUserRecentlyPlayedGames.php',
      apiKey,
      {'u': username, 'c': '$count'},
    );
    if (body is! List) throw const RaApiException('error_response');
    return body.whereType<Map<String, dynamic>>().map(RecentGame.fromJson).toList();
  }

  /// Games with achievements on system [consoleId]. Used to search for a game
  /// and to find a game's subsets, which RetroAchievements lists as separate games.
  Future<List<SystemGame>> getSystemGames(int consoleId, {required String apiKey}) async {
    final body = await _getJson('API_GetGameList.php', apiKey, {'i': '$consoleId', 'f': '1'});
    if (body is! List) throw const RaApiException('error_response');
    return body.whereType<Map<String, dynamic>>().map(SystemGame.fromJson).toList();
  }

  /// Game systems on RetroAchievements (active ones only).
  Future<List<RaConsole>> getConsoles({required String apiKey}) async {
    final body = await _getJson('API_GetConsoleIDs.php', apiKey, {'a': '1', 'g': '1'});
    if (body is! List) throw const RaApiException('error_response');
    return body
        .whereType<Map<String, dynamic>>()
        .map(RaConsole.fromJson)
        .where((c) => c.id > 0 && c.name.isNotEmpty)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  void close() => _http.close();
}
