// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'links.dart';
import 'models.dart';

class RaApiException implements Exception {
  const RaApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  bool get isAuthError => statusCode == 401 || statusCode == 403;

  @override
  String toString() => message;
}

/// Minimal client for the RetroAchievements Web API.
///
/// Docs: https://api-docs.retroachievements.org
/// Every user brings their own Web API key (retroachievements.org → Settings → Keys).
class RaClient {
  RaClient({required this.username, required this.apiKey, http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  static const String _base = 'https://retroachievements.org/API/';

  final String username;
  final String apiKey;
  final http.Client _http;

  Future<Map<String, dynamic>> _get(String endpoint, Map<String, String> params) async {
    final uri = Uri.parse('$_base$endpoint').replace(
      queryParameters: <String, String>{...params, 'y': apiKey},
    );

    final http.Response res;
    try {
      res = await _http
          .get(uri, headers: const {'User-Agent': kUserAgent})
          .timeout(const Duration(seconds: 15));
    } on Exception {
      throw const RaApiException('Could not reach RetroAchievements. Check your connection.');
    }

    if (res.statusCode == 401 || res.statusCode == 403) {
      throw RaApiException('Invalid username or Web API key.', statusCode: res.statusCode);
    }
    if (res.statusCode == 429) {
      throw RaApiException('Too many requests. Slowing down…', statusCode: res.statusCode);
    }
    if (res.statusCode != 200) {
      throw RaApiException('RetroAchievements returned HTTP ${res.statusCode}.',
          statusCode: res.statusCode);
    }

    final Object? body;
    try {
      body = jsonDecode(res.body);
    } on FormatException {
      throw const RaApiException('Unexpected response from RetroAchievements.');
    }
    if (body is! Map<String, dynamic>) {
      throw const RaApiException('Unexpected response from RetroAchievements.');
    }
    return body;
  }

  /// Last game played + Rich Presence for the configured user.
  Future<UserPresence> getPresence() async =>
      UserPresence.fromJson(await _get('API_GetUserProfile.php', {'u': username}));

  /// Game info plus which achievements the configured user has unlocked.
  Future<GameProgress> getGameProgress(int gameId) async => GameProgress.fromJson(
        await _get('API_GetGameInfoAndUserProgress.php', {'u': username, 'g': '$gameId'}),
      );

  void close() => _http.close();
}
