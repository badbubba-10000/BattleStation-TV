import 'dart:convert';
import 'dart:typed_data';

import 'background_assets.dart';
import 'theme_package.dart';

/// Bounded declarative JSON container. No archive paths, scripts or identity fields.
class BackgroundThemeFile {
  static const maxBytes = 34 * 1024 * 1024;
  static Future<Uint8List> export(
    BstvThemePackage theme,
    BackgroundAssets library,
  ) async {
    if (theme.backgrounds.assets.isEmpty) {
      return Uint8List.fromList(utf8.encode(theme.encode()));
    }
    final assets = <String, String>{};
    var total = 0;
    for (final id in theme.backgrounds.assets) {
      final data = await library.read(id);
      if (data == null) {
        throw const FormatException(
          'A background image is missing. Reimport it before exporting this theme.',
        );
      }
      total += data.length;
      if (total > 24 * 1024 * 1024) {
        throw const FormatException('Theme backgrounds exceed 24 MB.');
      }
      assets[id] = base64Encode(data);
    }
    final bytes = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': 'bstvtheme-assets',
          'version': 1,
          'theme': theme.toJson(),
          'assets': assets,
        }),
      ),
    );
    if (bytes.length > maxBytes) {
      throw const FormatException('Theme package is too large');
    }
    return bytes;
  }

  static Future<PreparedBackgroundTheme> prepare(List<int> bytes) async {
    if (bytes.length > maxBytes) {
      throw const FormatException('Theme file exceeds 34 MB.');
    }
    final json = jsonDecode(utf8.decode(bytes));
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Invalid theme file');
    }
    if (json['format'] == 'bstvtheme') {
      return PreparedBackgroundTheme(
        BstvThemePackage.decode(utf8.decode(bytes)),
        {},
      );
    }
    if (json['format'] != 'bstvtheme-assets' ||
        json['version'] != 1 ||
        json.keys.any(
          (k) => !{'format', 'version', 'theme', 'assets'}.contains(k),
        ) ||
        json['theme'] is! Map ||
        json['assets'] is! Map) {
      throw const FormatException('Unsupported theme package');
    }
    final theme = BstvThemePackage.decode(jsonEncode(json['theme']));
    final raw = json['assets'] as Map;
    if (raw.length > 24 || raw.length != theme.backgrounds.assets.length) {
      throw const FormatException('Invalid theme image inventory');
    }
    final assets = <String, Uint8List>{};
    var total = 0;
    for (final e in raw.entries) {
      if (e.key is! String ||
          !BackgroundAssets.validId(e.key) ||
          !theme.backgrounds.assets.contains(e.key) ||
          e.value is! String ||
          (e.value as String).length > 12 * 1024 * 1024) {
        throw const FormatException('Unsafe theme image entry');
      }
      final data = base64Decode(e.value);
      total += data.length;
      if (total > 24 * 1024 * 1024 ||
          await BackgroundAssets.validate(data) != e.key) {
        throw const FormatException(
          'Theme image checksum, dimensions or size is invalid',
        );
      }
      assets[e.key] = data;
    }
    return PreparedBackgroundTheme(theme, assets);
  }
}

class PreparedBackgroundTheme {
  PreparedBackgroundTheme(this.theme, this.assets);
  final BstvThemePackage theme;
  final Map<String, Uint8List> assets;
  Future<T> commit<T>(
    BackgroundAssets library,
    Future<T> Function(BstvThemePackage) apply,
  ) async {
    final created = await library.install(assets);
    try {
      for (final id in theme.backgrounds.assets) {
        if (await library.read(id) == null) {
          throw const FormatException(
            'A background image required by this theme is missing.',
          );
        }
      }
      return await apply(theme);
    } catch (_) {
      await library.rollback(created);
      rethrow;
    }
  }
}
