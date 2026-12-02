import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iptvmac/core/release_update.dart';

import 'release_update_test.dart' show fixture;

void main() {
  Map variants() {
    final data = fixture(platform: 'android');
    final assets = List<Map>.from(data['assets'] as List);
    for (final variant in ['Android-TV', 'Android-Mobile']) {
      for (final old in assets.toList().take(2)) {
        final name = (old['name'] as String).replaceFirst(
          '.apk',
          '-$variant.apk',
        );
        assets.add({
          ...old,
          'name': name,
          'browser_download_url': (old['browser_download_url'] as String)
              .replaceFirst('.apk', '-$variant.apk'),
        });
      }
    }
    data['assets'] = assets;
    return data;
  }

  test(
    'TV and mobile choose their own asset; universal clients stay universal',
    () {
      for (final entry in [
        ('android-tv', '-Android-TV.apk'),
        ('android-mobile', '-Android-Mobile.apk'),
        ('android', 'Build-8.apk'),
      ]) {
        final release = AppRelease.fromJson(
          variants(),
          UpdateIdentity.bstv,
          entry.$1,
        )!;
        expect(release.package.name, endsWith(entry.$2));
      }
    },
  );
  test(
    'dedicated variants can migrate using verified legacy universal assets',
    () {
      for (final platform in ['android-tv', 'android-mobile']) {
        expect(
          AppRelease.fromJson(
            fixture(platform: 'android'),
            UpdateIdentity.bstv,
            platform,
          )!.package.name,
          endsWith('Build-8.apk'),
        );
      }
    },
  );
  test(
    'another variant cannot substitute for a missing compatible package',
    () {
      final data = variants();
      data['assets'] = (data['assets'] as List)
          .where((a) => (a['name'] as String).contains('-Android-Mobile.apk'))
          .toList();
      expect(
        () => AppRelease.fromJson(data, UpdateIdentity.bstv, 'android-tv'),
        throwsA(isA<UpdateFailure>()),
      );
    },
  );
  test(
    'malformed beta tag does not abort the feed before a valid release',
    () async {
      final bad = fixture(beta: true)..['tag_name'] = 'v2.5.0-beta..1';
      final client = ReleaseClient(
        client: MockClient(
          (_) async => http.Response(jsonEncode([bad, fixture()]), 200),
        ),
        identity: UpdateIdentity.bstv,
      );
      final result = await client.discover(platform: 'windows', beta: true);
      expect(result.release?.version.core, '2.5.0');
    },
  );
}
