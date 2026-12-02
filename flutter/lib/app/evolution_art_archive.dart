import 'dart:convert';
import 'dart:typed_data';

import 'package:iptvmac/bstv/background_assets.dart';

/// Content artwork travels only in an explicitly requested encrypted backup.
abstract final class EvolutionArtArchive {
  static Future<Map<String, String>> capture(
    Map<String, dynamic> archive,
    BackgroundAssets? assets,
  ) async {
    final ids = <String>{};
    for (final row in archive['records'] as List) {
      if (row['kind'] != 'title') continue;
      for (final field in ['posterAsset', 'backdropAsset', 'thumbnailAsset']) {
        final id = (row['data'] as Map)[field];
        if (id is String) ids.add(id);
      }
    }
    final result = <String, String>{};
    var total = 0;
    for (final id in ids) {
      if (assets == null)
        throw const FormatException(
          'Artwork service is unavailable for this backup.',
        );
      final bytes = await assets.read(id);
      if (bytes == null)
        throw const FormatException(
          'A referenced local image is missing. Restore its original artwork or import it again before backup.',
        );
      total += bytes.length;
      if (total > 8 * 1024 * 1024)
        throw const FormatException(
          'Content artwork in one backup must be at most 8 MB.',
        );
      result[id] = base64Encode(bytes);
    }
    return result;
  }

  static Future<Map<String, Uint8List>> validate(Object? raw) async {
    if (raw == null) return {};
    if (raw is! Map || raw.length > 1000)
      throw const FormatException('Invalid content artwork archive.');
    var total = 0;
    final result = <String, Uint8List>{};
    for (final entry in raw.entries) {
      if (entry.key is! String ||
          !BackgroundAssets.validId(entry.key as String) ||
          entry.value is! String ||
          (entry.value as String).length > 12 * 1024 * 1024)
        throw const FormatException('Invalid archived image.');
      final bytes = base64Decode(entry.value as String);
      total += bytes.length;
      if (total > 8 * 1024 * 1024 ||
          await BackgroundAssets.validate(bytes) != entry.key)
        throw const FormatException('Invalid artwork checksum or size.');
      result[entry.key as String] = bytes;
    }
    return result;
  }
}
