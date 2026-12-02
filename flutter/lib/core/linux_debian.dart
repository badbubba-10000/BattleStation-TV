import 'dart:io';

import 'release_update.dart';

typedef DebianCommand = Future<ProcessResult> Function(String, List<String>);

/// Reads package metadata without executing maintainer scripts or requesting root.
class LinuxDebian {
  static String packageName(UpdateIdentity identity) =>
      switch (identity.packageId) {
        'tv.battlestation.bstv' => 'battlestation-tv',
        'com.getetv.player' => 'get-etv',
        _ => throw const UpdateFailure('Unknown Linux application identity.'),
      };

  static String version(UpdateVersion value) =>
      '${value.core}${value.pre.isEmpty ? '' : '~${value.pre}'}-${value.build}';

  static bool validHeader(List<int> bytes) =>
      bytes.length >= 8 && String.fromCharCodes(bytes.take(8)) == '!<arch>\n';

  static bool matchesMetadata(
    String output,
    UpdateIdentity identity,
    UpdateVersion target,
  ) {
    if (output.length > 16384) return false;
    final fields = <String, String>{};
    for (final line in output.trim().split('\n')) {
      final match = RegExp(r'^(Package|Version|Architecture):\s*(\S+)\s*$')
          .firstMatch(line);
      if (match == null || fields.containsKey(match[1])) return false;
      fields[match[1]!] = match[2]!;
    }
    return fields['Package'] == packageName(identity) &&
        fields['Version'] == version(target) &&
        fields['Architecture'] == 'amd64';
  }

  static Future<void> validate(
    File file,
    UpdateIdentity identity,
    UpdateVersion target, {
    DebianCommand? run,
  }) async {
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const UpdateFailure('The verified DEB is not a regular file.');
    }
    final input = await file.open();
    try {
      if (!validHeader(await input.read(8))) {
        throw const UpdateFailure(
          'The verified download is not a Debian package.',
        );
      }
    } finally {
      await input.close();
    }
    final command =
        run ??
        (String executable, List<String> args) => Process.run(executable, args);
    final ProcessResult result;
    try {
      result = await command('/usr/bin/dpkg-deb', [
        '--field',
        file.absolute.path,
        'Package',
        'Version',
        'Architecture',
      ]);
    } catch (_) {
      throw const UpdateFailure(
        'DEB validation requires the system dpkg-deb tool. No installer was opened.',
      );
    }
    if (result.exitCode != 0 ||
        !matchesMetadata('${result.stdout}', identity, target)) {
      throw const UpdateFailure(
        'DEB application identity, version or amd64 architecture validation failed. No installer was opened.',
      );
    }
  }

  static Future<void> handoff(
    File file, {
    required Future<bool> Function(Uri) open,
  }) async {
    if (!await open(file.absolute.uri)) {
      throw const UpdateFailure(
        'No graphical DEB installer could be opened. Open the verified download in Files and choose the system Package Installer. Install a graphical package handler through your distribution Software Manager if needed. No privileged command was run.',
      );
    }
  }
}
