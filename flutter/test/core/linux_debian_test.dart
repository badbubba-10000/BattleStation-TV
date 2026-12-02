import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/core/linux_debian.dart';
import 'package:iptvmac/core/release_update.dart';

void main() {
  final target = UpdateVersion.parse('2.14.0+17');
  const id = UpdateIdentity.bstv;
  const metadata =
      'Package: battlestation-tv\nVersion: 2.14.0-17\nArchitecture: amd64\n';
  test(
    'DEB identity, version, architecture and prerelease mapping are strict',
    () {
      expect(LinuxDebian.version(target), '2.14.0-17');
      expect(
        LinuxDebian.version(UpdateVersion.parse('2.14.0-beta.1+17')),
        '2.14.0~beta.1-17',
      );
      expect(LinuxDebian.matchesMetadata(metadata, id, target), isTrue);
      expect(
        LinuxDebian.matchesMetadata(metadata, UpdateIdentity.getEtv, target),
        isFalse,
      );
      for (final invalid in [
        metadata.replaceAll('amd64', 'arm64'),
        metadata.replaceAll('2.14.0-17', '2.13.0-16'),
        metadata + 'Package: battlestation-tv\n',
        metadata.replaceAll('Architecture: amd64\n', ''),
      ]) {
        expect(LinuxDebian.matchesMetadata(invalid, id, target), isFalse);
      }
    },
  );
  test('DEB inspection passes an absolute argument to an unprivileged read-only tool', () async {
    final dir = await Directory.systemTemp.createTemp('deb-validation-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/--synthetic name.deb');
    await file.writeAsString('!<arch>\n');
    var calls = 0;
    Future<ProcessResult> inspect(String executable, List<String> args) async {
      calls++;
      expect(executable, '/usr/bin/dpkg-deb');
      expect(args, [
        '--field',
        file.absolute.path,
        'Package',
        'Version',
        'Architecture',
      ]);
      return ProcessResult(1, 0, metadata, '');
    }

    await LinuxDebian.validate(file, id, target, run: inspect);
    expect(calls, 1);
    await file.writeAsString('not-a-deb');
    await expectLater(
      LinuxDebian.validate(file, id, target, run: inspect),
      throwsA(isA<UpdateFailure>()),
    );
    expect(calls, 1);
  });
  test(
    'metadata errors and non-regular files cannot reach installer handoff',
    () async {
      final dir = await Directory.systemTemp.createTemp('deb-rejection-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/candidate.deb');
      await file.writeAsString('!<arch>\n');
      await expectLater(
        LinuxDebian.validate(
          file,
          id,
          target,
          run: (_, _) async =>
              ProcessResult(1, 0, metadata.replaceAll('amd64', 'arm64'), ''),
        ),
        throwsA(isA<UpdateFailure>()),
      );
      await expectLater(
        LinuxDebian.validate(File(dir.path), id, target),
        throwsA(isA<UpdateFailure>()),
      );
    },
  );
  test(
    'graphical handoff uses a file URI and reports missing handlers clearly',
    () async {
      final file = File('synthetic downloaded package.deb');
      await LinuxDebian.handoff(
        file,
        open: (uri) async {
          expect(uri.scheme, 'file');
          expect(uri, file.absolute.uri);
          return true;
        },
      );
      await expectLater(
        LinuxDebian.handoff(file, open: (_) async => false),
        throwsA(
          isA<UpdateFailure>().having(
            (e) => e.message,
            'fallback',
            contains('No privileged command'),
          ),
        ),
      );
    },
  );
}
