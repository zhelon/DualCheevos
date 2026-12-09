// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'dart:convert';

import 'package:dualcheevos/src/update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _dl = 'https://github.com/zhelon/DualCheevos/releases/download/v0.2.0';

Map<String, dynamic> _release({String tag = 'v0.2.0', List<Map<String, String>>? assets}) => {
      'tag_name': tag,
      'html_url': 'https://github.com/zhelon/DualCheevos/releases/tag/$tag',
      'body': ' Gamer UI \n',
      'assets': assets ??
          [
            {'name': 'app-armeabi-v7a-release.apk', 'browser_download_url': '$_dl/app-armeabi-v7a-release.apk'},
            {'name': 'app-arm64-v8a-release.apk', 'browser_download_url': '$_dl/app-arm64-v8a-release.apk'},
          ],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('compareVersions', () {
    test('orders by number, not text', () {
      expect(compareVersions('0.10.0', '0.9.0'), greaterThan(0));
      expect(compareVersions('v0.2.0', '0.2.0'), 0);
      expect(compareVersions('0.2', '0.2.0'), 0);
      expect(compareVersions('0.1.0', '0.2.0'), lessThan(0));
      expect(compareVersions('1.0.0-beta', '0.9.9'), greaterThan(0));
    });
  });

  group('parseRelease', () {
    test('prefers the arm64 APK and strips the v', () {
      final u = parseRelease(_release())!;
      expect(u.version, '0.2.0');
      expect(u.apkUrl, '$_dl/app-arm64-v8a-release.apk');
      expect(u.notes, 'Gamer UI');
    });

    test('ignores APKs that are not from this project', () {
      final u = parseRelease(_release(assets: [
        {'name': 'evil.apk', 'browser_download_url': 'https://example.com/evil.apk'},
      ]));
      expect(u, isNull);
    });

    test('null without an APK', () {
      expect(parseRelease(_release(assets: [])), isNull);
    });
  });

  group('checkForUpdate', () {
    UpdateService service(http.Response response) =>
        UpdateService(client: MockClient((_) async => response));

    test('returns a newer release', () async {
      final u = await service(http.Response(jsonEncode(_release()), 200)).checkForUpdate();
      expect(u?.version, '0.2.0');
    });

    test('null when the release is not newer', () async {
      final u = await service(http.Response(jsonEncode(_release(tag: 'v0.1.0')), 200))
          .checkForUpdate();
      expect(u, isNull);
    });

    test('null when nothing is published yet', () async {
      expect(await service(http.Response('{}', 404)).checkForUpdate(), isNull);
    });

    test('throws on server errors', () {
      expect(service(http.Response('', 500)).checkForUpdate(), throwsA(isA<http.ClientException>()));
    });
  });
}
