import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iptvmac/core/release_update.dart';
import 'package:iptvmac/app/update_manager.dart';

import 'release_update_test.dart' as fixture;

void main() {
  for (final change in ['none', 'tampered', 'missing', 'channel', 'identity']) {
    test('pending installer survives restart safely: $change', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final folder = await Directory.systemTemp.createTemp('pending-update-');
      addTearDown(() => folder.delete(recursive: true));
      var requests = 0;
      ReleaseClient client() => ReleaseClient(
        identity: UpdateIdentity.bstv,
        client: MockClient((r) async {
          requests++;
          if (r.url.host == 'api.github.com') {
            return http.Response(jsonEncode(fixture.fixture()), 200);
          }
          if (r.url.path.endsWith('.sha256')) {
            return http.Response('${sha256.convert(fixture.bytes)}', 200);
          }
          return http.Response.bytes(fixture.bytes, 200);
        }),
      );
      final host = fixture.FakeInstallHost(folder);
      UpdateManager manager() => UpdateManager(
        storage: prefs,
        client: client(),
        platform: 'windows',
        installedVersion: '2.4.0+7',
        host: host,
      );
      final first = manager();
      await first.check(manual: true);
      await first.download();
      expect(first.phase, UpdatePhase.ready);
      final file = first.verifiedFile!;
      first.dispose();
      if (change == 'tampered') {
        await file.writeAsBytes(List.filled(fixture.bytes.length, 0));
      }
      if (change == 'missing') await file.delete();
      if (change == 'channel') await prefs.setBool('updates.v2.beta', true);
      if (change == 'identity') {
        final record =
            jsonDecode(prefs.getString('updates.v2.verified')!) as Map;
        record['repository'] = UpdateIdentity.getEtv.repo;
        await prefs.setString('updates.v2.verified', jsonEncode(record));
      }
      final before = requests;
      final second = manager();
      addTearDown(second.dispose);
      await second.restoreVerifiedDownload();
      expect(
        requests,
        before,
        reason: 'Restoration performs no network downloads',
      );
      if (change == 'none') {
        expect(second.phase, UpdatePhase.ready);
        expect(second.showNotification, isTrue);
        await second.download();
        expect(
          requests,
          before,
          reason: 'Download Only reuses the verified file',
        );
        await second.install(approved: false);
        expect(host.installs, 0);
        await second.install(approved: true);
        expect(host.installs, 1);
        expect(host.validations, greaterThanOrEqualTo(3));
      } else {
        expect(second.verifiedFile, isNull);
        expect(prefs.getString('updates.v2.verified'), isNull);
        expect(host.installs, 0);
      }
    });
  }
}
