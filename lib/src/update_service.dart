// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'links.dart';

/// A newer release published on GitHub.
class AppUpdate {
  const AppUpdate({
    required this.version,
    required this.apkUrl,
    required this.pageUrl,
    this.notes = '',
  });

  /// Without the leading "v", e.g. "0.2.0".
  final String version;

  /// Direct download of the APK asset.
  final String apkUrl;

  /// The release page, for people who prefer to download it themselves.
  final String pageUrl;

  /// Release notes (Markdown as written on GitHub).
  final String notes;
}

/// Compares "1.2.3"-style versions (an optional leading "v" and any "-beta" or
/// "+build" suffix are ignored). Negative when [a] is older than [b].
int compareVersions(String a, String b) {
  List<int> parts(String v) {
    var s = v.trim();
    if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
    s = s.split(RegExp(r'[-+]')).first;
    return s.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  }

  final pa = parts(a);
  final pb = parts(b);
  for (var i = 0; i < pa.length || i < pb.length; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x.compareTo(y);
  }
  return 0;
}

/// Reads a GitHub "latest release" response. Null when it has no APK we can
/// install.
AppUpdate? parseRelease(Map<String, dynamic> json) {
  final tag = json['tag_name'];
  if (tag is! String || tag.isEmpty) return null;

  // Only download from this project's own releases.
  const prefix = '$kRepoUrl/releases/download/';
  final apks = <String, String>{};
  for (final asset in (json['assets'] as List?) ?? const []) {
    if (asset is! Map) continue;
    final name = asset['name'];
    final url = asset['browser_download_url'];
    if (name is String && url is String && name.endsWith('.apk') && url.startsWith(prefix)) {
      apks[name] = url;
    }
  }
  if (apks.isEmpty) return null;

  // Handhelds like the AYN Thor are arm64: prefer that build, else any APK.
  final arm64 = apks.keys.where((n) => n.contains('arm64')).firstOrNull;
  final apkUrl = apks[arm64 ?? apks.keys.first]!;

  return AppUpdate(
    version: tag.startsWith('v') ? tag.substring(1) : tag,
    apkUrl: apkUrl,
    pageUrl: (json['html_url'] as String?) ?? '$kRepoUrl/releases/latest',
    notes: ((json['body'] as String?) ?? '').trim(),
  );
}

/// Checks GitHub for a newer release and installs it.
///
/// Installing goes through Android's package installer: the user confirms it,
/// and Android only accepts it if the APK is signed with the same key.
class UpdateService {
  UpdateService({http.Client? client}) : _http = client ?? http.Client();

  static const _channel = MethodChannel('dualcheevos/update');
  static final _latestUri = Uri.parse(
    'https://api.github.com/repos/${kRepoUrl.substring('https://github.com/'.length)}/releases/latest',
  );

  final http.Client _http;

  /// The installed version (from the APK), or [kAppVersion] off Android.
  Future<String> currentVersion() async {
    try {
      return await _channel.invokeMethod<String>('currentVersion') ?? kAppVersion;
    } on MissingPluginException {
      return kAppVersion;
    }
  }

  /// The latest release if it is newer than the installed version, else null.
  /// Throws on network or response errors.
  Future<AppUpdate?> checkForUpdate() async {
    final res = await _http
        .get(_latestUri, headers: const {
          'User-Agent': kUserAgent,
          'Accept': 'application/vnd.github+json',
        })
        .timeout(const Duration(seconds: 15));
    // 404: no release published yet.
    if (res.statusCode == 404) return null;
    if (res.statusCode != 200) throw http.ClientException('HTTP ${res.statusCode}', _latestUri);

    final body = jsonDecode(res.body);
    if (body is! Map<String, dynamic>) return null;
    final update = parseRelease(body);
    if (update == null) return null;
    final current = await currentVersion();
    return compareVersions(update.version, current) > 0 ? update : null;
  }

  /// Downloads the APK and opens Android's installer. Completes once the
  /// installer is shown.
  Future<void> downloadAndInstall(AppUpdate update) =>
      _channel.invokeMethod<void>('install', {'url': update.apkUrl});
}
