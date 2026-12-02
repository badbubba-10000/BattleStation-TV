import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';

/// App-owned, content-addressed images only. A null root is isolated Demo memory.
class BackgroundAssets {
  BackgroundAssets(this.root);
  final Directory? root;
  final _memory = <String, Uint8List>{};
  static const maxBytes = 8 * 1024 * 1024, maxPixels = 16 * 1024 * 1024;
  static bool validId(String id) =>
      RegExp(r'^[a-f0-9]{64}\.(png|jpg|webp)$').hasMatch(id);
  static Future<String> validate(Uint8List bytes) async {
    if (bytes.length < 12 || bytes.length > maxBytes) {
      throw const FormatException(
        'Image must be a valid PNG, JPEG or WebP, at most 8 MB.',
      );
    }
    final ext =
        bytes[0] == 137 && bytes[1] == 80 && bytes[2] == 78 && bytes[3] == 71
        ? 'png'
        : bytes[0] == 255 && bytes[1] == 216 && bytes[2] == 255
        ? 'jpg'
        : ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
              ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP'
        ? 'webp'
        : null;
    if (ext == null) {
      throw const FormatException('Unsupported image. Use PNG, JPEG or WebP.');
    }
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    ui.Image? image;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      if (descriptor.width <= 0 ||
          descriptor.height <= 0 ||
          descriptor.width > 8192 ||
          descriptor.height > 8192 ||
          descriptor.width * descriptor.height > maxPixels) {
        throw const FormatException(
          'Image dimensions exceed 8192 pixels or 16 megapixels.',
        );
      }
      codec = await descriptor.instantiateCodec(targetWidth: 64);
      if (codec.frameCount > 1) {
        throw const FormatException(
          'Animated backgrounds are not supported. Choose a static image.',
        );
      }
      image = (await codec.getNextFrame()).image;
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Image is corrupt or cannot be decoded.');
    } finally {
      image?.dispose();
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
    return '${sha256.convert(bytes)}.$ext';
  }

  Future<Uint8List?> read(String id) async {
    if (!validId(id)) return null;
    if (root != null && _memory.containsKey(id)) return _memory[id];
    if (root == null) return _memory[id];
    final f = File('${root!.path}/$id');
    if (await FileSystemEntity.type(f.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await f.length() > maxBytes) {
      return null;
    }
    final bytes = await f.readAsBytes();
    if ('${sha256.convert(bytes)}.${id.split('.').last}' != id) return null;
    _memory[id] = bytes;
    if (_memory.length > 3) _memory.remove(_memory.keys.first);
    return bytes;
  }

  Future<List<String>> list() async {
    if (root == null) return _memory.keys.toList();
    if (!await root!.exists()) return [];
    if (await FileSystemEntity.type(root!.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FormatException(
        'Background library cannot be a linked directory.',
      );
    }
    return [
      await for (final f in root!.list(followLinks: false))
        if (f is File && validId(f.uri.pathSegments.last))
          f.uri.pathSegments.last,
    ];
  }

  Future<List<String>> install(Map<String, Uint8List> entries) async {
    if (root == null &&
        ({..._memory, ...entries}.values.fold<int>(0, (n, b) => n + b.length) >
                24 * 1024 * 1024 ||
            {..._memory, ...entries}.length > 24)) {
      throw const FormatException(
        'Demo image library is limited to 24 images / 24 MB.',
      );
    }
    if (entries.length > 24 ||
        entries.values.fold<int>(0, (a, b) => a + b.length) >
            24 * 1024 * 1024) {
      throw const FormatException(
        'Background package exceeds 24 images or 24 MB.',
      );
    }
    for (final e in entries.entries) {
      if (await validate(e.value) != e.key) {
        throw const FormatException('Image checksum or type does not match.');
      }
    }
    final created = <String>[];
    try {
      if (root != null) {
        await root!.create(recursive: true);
        if (await FileSystemEntity.type(root!.path, followLinks: false) !=
            FileSystemEntityType.directory) {
          throw const FormatException('Unsafe background library directory.');
        }
      }
      for (final e in entries.entries) {
        final old = await read(e.key);
        if (old != null) continue;
        if (root == null) {
          _memory[e.key] = e.value;
        } else {
          final target = File('${root!.path}/${e.key}');
          if (await FileSystemEntity.type(target.path, followLinks: false) !=
              FileSystemEntityType.notFound) {
            throw const FormatException(
              'Existing image file is invalid; current theme retained.',
            );
          }
          final part = File(
            '${target.path}.${DateTime.now().microsecondsSinceEpoch}.pending',
          );
          try {
            await part.writeAsBytes(e.value, flush: true);
            await part.rename(target.path);
          } finally {
            if (await part.exists()) await part.delete();
          }
        }
        created.add(e.key);
      }
      return created;
    } catch (_) {
      await rollback(created);
      rethrow;
    }
  }

  Future<void> rollback(List<String> created) async {
    for (final id in created) {
      if (!validId(id)) continue;
      if (root != null) _memory.remove(id);
      if (root == null) {
        _memory.remove(id);
      } else {
        final f = File('${root!.path}/$id');
        if (await FileSystemEntity.type(f.path, followLinks: false) ==
            FileSystemEntityType.file) {
          await f.delete();
        }
      }
    }
  }
}
