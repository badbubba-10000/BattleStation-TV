import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iptvmac/app/artwork_cache.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/app/update_manager.dart';
import 'package:iptvmac/bstv/identity.dart';
import 'package:iptvmac/core/release_update.dart';
import 'package:iptvmac/core/linux_appimage.dart';

Map<String, dynamic> linuxRelease(UpdateIdentity id) {
  final name = '${id.prefix}-2.14.0-Build17-Linux-amd64.deb';
  Map<String, dynamic> asset(String name, int size) => {
    'name': name,
    'size': size,
    'browser_download_url':
        'https://github.com/${id.repo}/releases/download/v2.14.0+17/$name',
  };
  return {
    'draft': false,
    'prerelease': false,
    'tag_name': 'v2.14.0+17',
    'name': 'Synthetic Linux release',
    'body': '',
    'published_at': '2026-12-02T12:00:00Z',
    'html_url': 'https://github.com/${id.repo}/releases/tag/v2.14.0+17',
    'assets': [asset(name, 4), asset('$name.sha256', 180)],
  };
}

class InstallProbe extends UpdateInstallHost {
  InstallProbe(this.directory);
  final Directory directory;
  int validations = 0, installs = 0;
  bool rejectInstall = false;
  @override
  Future<Directory> folder() async => directory;
  @override
  Future<void> validate(File file, AppRelease release) async {
    validations++;
  }

  @override
  Future<void> install(
    File file,
    AppRelease release, {
    required bool restart,
  }) async {
    installs++;
    if (rejectInstall) throw const UpdateFailure('No graphical handler');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('AppImage header rejects APKs, wrong architectures and unsupported container versions', () {
    final header = List<int>.filled(64, 0);
    header.setRange(0, 6, [0x7f, 0x45, 0x4c, 0x46, 2, 1]);
    header.setRange(8, 11, [0x41, 0x49, 2]);
    header[18] = 62;
    expect(LinuxAppImage.validHeader(header), isTrue);
    expect(LinuxAppImage.validHeader([0x50, 0x4b, 3, 4]), isFalse);
    header[18] = 183;
    expect(LinuxAppImage.validHeader(header), isFalse);
    header[18] = 62;
    header[10] = 1;
    expect(LinuxAppImage.validHeader(header), isFalse);
  });
  test('native Linux selects desktop controls and Linux updates independently of TV flavor', () {
    expect(desktopPlatform(TargetPlatform.linux), isTrue);
    expect(desktopPlatform(TargetPlatform.windows), isTrue);
    expect(desktopPlatform(TargetPlatform.android), isFalse);
    expect(desktopPlatform(TargetPlatform.macOS), isFalse);
    expect(
      nativeUpdatePlatform(TargetPlatform.linux, desktop: true, flavor: 'tv'),
      'linux',
    );
    expect(
      nativeUpdatePlatform(TargetPlatform.windows, desktop: true),
      'windows',
    );
    expect(
      nativeUpdatePlatform(
        TargetPlatform.android,
        desktop: false,
        flavor: 'tv',
      ),
      'android-tv',
    );
    expect(
      nativeUpdatePlatform(
        TargetPlatform.android,
        desktop: false,
        flavor: 'mobile',
      ),
      'android-mobile',
    );
  });
  test('Linux temporary artwork caches and native identities remain edition-specific', () {
    expect(
      linuxArtworkCacheKey(UpdateIdentity.bstv.packageId),
      isNot(linuxArtworkCacheKey(UpdateIdentity.getEtv.packageId)),
    );
    final cmake = File('linux/CMakeLists.txt').readAsStringSync();
    expect(
      cmake,
      contains('set(APPLICATION_ID "${BstvIdentity.applicationId}")'),
    );
    expect(
      File('linux/packaging/${BstvIdentity.applicationId}.desktop')
          .existsSync(),
      isTrue,
    );
    expect(
      File('linux/packaging/${BstvIdentity.applicationId}.png').existsSync(),
      isTrue,
    );
  });
  for (final id in [UpdateIdentity.bstv, UpdateIdentity.getEtv]) {
    test(
      '${id.prefix} selects only its amd64 DEB asset and mandatory checksum',
      () {
        final fixture = linuxRelease(id);
        final r = AppRelease.fromJson(fixture, id, 'linux')!;
        expect(r.package.name, endsWith('-Linux-amd64.deb'));
        expect(r.version.key, '2.14.0+17');
        final other = id == UpdateIdentity.bstv
            ? UpdateIdentity.getEtv
            : UpdateIdentity.bstv;
        expect(
          () => AppRelease.fromJson(fixture, other, 'linux'),
          throwsA(isA<UpdateFailure>()),
        );
        expect(
          () => AppRelease.fromJson(fixture, id, 'windows'),
          throwsA(isA<UpdateFailure>()),
        );
        final missing = {
          ...fixture,
          'assets': [(fixture['assets'] as List).first],
        };
        expect(
          () => AppRelease.fromJson(missing, id, 'linux'),
          throwsA(isA<UpdateFailure>()),
        );
        final ambiguous = {
          ...fixture,
          'assets': [
            ...fixture['assets'] as List,
            (fixture['assets'] as List).first,
          ],
        };
        expect(
          () => AppRelease.fromJson(ambiguous, id, 'linux'),
          throwsA(isA<UpdateFailure>()),
        );
      },
    );
  }
  test('Linux download waits for approval and graphical handoff never stops playback', () async {
    SharedPreferences.setMockInitialValues({'sentinel': 'retained'});
    final prefs = await SharedPreferences.getInstance();
    final temp = await Directory.systemTemp.createTemp('linux-update-test-');
    addTearDown(() => temp.delete(recursive: true));
    final id = UpdateIdentity.current;
    final data = linuxRelease(id);
    final bytes = [1, 2, 3, 4];
    final name = (data['assets'] as List).first['name'];
    final client = ReleaseClient(
      identity: id,
      client: MockClient((request) async {
        if (request.url.host == 'api.github.com')
          return http.Response(jsonEncode(data), 200);
        if (request.url.path.endsWith('.sha256'))
          return http.Response('${sha256.convert(bytes)}  $name', 200);
        return http.Response.bytes(bytes, 200);
      }),
    );
    final host = InstallProbe(temp);
    final manager = UpdateManager(
      storage: prefs,
      client: client,
      platform: 'linux',
      installedVersion: '2.13.0+16',
      host: host,
    );
    addTearDown(manager.dispose);
    final previous = UpdateLifecycle.prepare;
    var stopped = false;
    UpdateLifecycle.prepare = () async {
      stopped = true;
    };
    addTearDown(() => UpdateLifecycle.prepare = previous);
    expect(manager.supported, isTrue);
    await manager.check(manual: true);
    expect(manager.newer, isTrue);
    await manager.download();
    expect(manager.phase, UpdatePhase.ready);
    expect(await manager.verifiedFile!.readAsBytes(), bytes);
    expect(host.installs, 0);
    await manager.install(approved: false);
    expect(host.installs, 0);
    await manager.install(approved: true, resetAppearance: true);
    expect(host.installs, 1);
    expect(host.validations, 2);
    expect(stopped, isFalse);
    expect(manager.status, contains('installer requested'));
    host.rejectInstall = true;
    await manager.install(approved: true);
    expect(manager.phase, UpdatePhase.ready);
    expect(manager.verifiedFile, isNotNull);
    expect(manager.status, contains('Verified DEB:'));
    expect(stopped, isFalse);
    expect(prefs.getString('sentinel'), 'retained');
    expect(prefs.getString('updates.v2.pending'), isNull);
  });
}
