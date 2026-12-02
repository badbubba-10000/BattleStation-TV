import 'dart:io';

/// Checks the Linux type-2 x86-64 container without mounting or executing it.
/// Publisher trust and the expected SHA-256 come from the existing edition's
/// trusted release protocol; a valid header alone never establishes trust.
class LinuxAppImage {
  static bool validHeader(List<int> header) =>
      header.length >= 64 &&
      header[0] == 0x7f &&
      header[1] == 0x45 &&
      header[2] == 0x4c &&
      header[3] == 0x46 &&
      header[4] == 2 &&
      header[5] == 1 &&
      header[8] == 0x41 &&
      header[9] == 0x49 &&
      header[10] == 2 &&
      header[18] == 62 &&
      header[19] == 0;

  static Future<bool> validate(File file) async {
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
        FileSystemEntityType.file)
      return false;
    final input = await file.open();
    try {
      return validHeader(await input.read(64));
    } finally {
      await input.close();
    }
  }
}
