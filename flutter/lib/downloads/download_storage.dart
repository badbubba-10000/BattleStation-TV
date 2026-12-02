import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';

class StorageFailure implements Exception {
  const StorageFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

class StorageStatus {
  const StorageStatus({required this.name, this.freeBytes, this.maxFileBytes});
  final String name;
  final int? freeBytes, maxFileBytes;
}

/// Local configuration, deliberately separate from shareable appearance themes.
class DownloadStorage {
  DownloadStorage({required this.config, required this.internal});
  final File config;
  final String internal;
  static const channel = MethodChannel('tv.battlestation.bstv/storage');
  String? movies, series;
  String? configurationError;
  final _unconfigured = <bool>{};
  String destination(bool episode) => _unconfigured.contains(episode)
      ? 'Unavailable storage preferences: choose this destination again'
      : (episode ? series : movies) ?? internal;
  Future<void> load() async {
    if (!await config.exists()) return;
    try {
      final data = jsonDecode(await config.readAsString());
      if (data is! Map || data['version'] != 1) {
        throw const FormatException('Invalid storage preferences');
      }
      movies = data['movies'] as String?;
      series = data['series'] as String?;
      if (data['invalidMovies'] == true) _unconfigured.add(false);
      if (data['invalidSeries'] == true) _unconfigured.add(true);
    } catch (_) {
      configurationError = 'Storage preferences are unreadable. Choose both destinations again. Existing downloads are preserved.';
      _unconfigured.addAll([false, true]);
    }
  }

  Future<Uri?> pick() async {
    if (Platform.isWindows || Platform.isLinux) {
      final path = await FilePicker.getDirectoryPath();
      return path == null ? null : Uri.directory(path, windows: true);
    }
    return FileDownloader().uri.pickDirectory(persistedUriPermission: true);
  }

  Future<void> choose(bool episode, String? path) async {
    if (path != null) await validate(path);
    final nextMovies = episode ? movies : path;
    final nextSeries = episode ? path : series;
    await config.parent.create(recursive: true);
    final temp = File('${config.path}.tmp');
    await temp.writeAsString(
      jsonEncode({
        'version': 1,
        'movies': nextMovies,
        'series': nextSeries,
        'invalidMovies': _unconfigured.contains(false) && episode,
        'invalidSeries': _unconfigured.contains(true) && !episode,
      }),
      flush: true,
    );
    await temp.rename(config.path);
    movies = nextMovies;
    series = nextSeries;
    _unconfigured.remove(episode);
    if (_unconfigured.isEmpty) configurationError = null;
  }

  String normalize(Uri uri) =>
      uri.scheme == 'file' ? uri.toFilePath() : uri.toString();
  Future<StorageStatus> validate(String path, {int requiredBytes = 0}) async {
    try {
      final uri = Uri.tryParse(path);
      if (uri?.scheme == 'content') {
        if (!Platform.isAndroid) {
          throw const StorageFailure('SAF destinations require Android.');
        }
        final value = await channel.invokeMapMethod<String, dynamic>(
          'directoryInfo',
          path,
        );
        if (value == null || value['writable'] != true) {
          throw const StorageFailure(
            'Permission revoked, drive unavailable, or folder is read-only. Select the destination again.',
          );
        }
        final status = StorageStatus(
          name: value['name'] as String? ?? 'Selected Android folder',
          freeBytes: value['freeBytes'] as int?,
          maxFileBytes: value['maxFileBytes'] as int?,
        );
        checkCapacity(status, requiredBytes);
        return status;
      }
      final folder = Directory(path);
      if (!await folder.exists()) {
        throw const StorageFailure(
          'Destination is missing or disconnected. Reconnect it or choose another folder.',
        );
      }
      final probe = File(
        '${folder.path}${Platform.pathSeparator}.tv-write-probe-${Random.secure().nextInt(1 << 32)}',
      );
      await probe.create(exclusive: true);
      try {
        await probe.writeAsBytes([0], flush: true);
      } finally {
        await probe.delete();
      }
      Map<String, dynamic>? info;
      try {
        info = await channel.invokeMapMethod<String, dynamic>(
          'directoryInfo',
          path,
        );
      } on MissingPluginException {
        /* Pure Dart test hosts have no native capacity API. */
      }
      final status = StorageStatus(
        name: path,
        freeBytes: info?['freeBytes'] as int?,
        maxFileBytes: info?['maxFileBytes'] as int?,
      );
      checkCapacity(status, requiredBytes);
      return status;
    } on StorageFailure {
      rethrow;
    } catch (_) {
      throw const StorageFailure(
        'Storage validation failed: unavailable, read-only, full, or permission denied. No alternate destination was used.',
      );
    }
  }

  static void checkCapacity(StorageStatus status, int required) {
    if (status.freeBytes != null &&
        status.freeBytes! < required + 1024 * 1024) {
      throw const StorageFailure(
        'Insufficient space at the selected destination.',
      );
    }
    if (status.maxFileBytes != null && required > status.maxFileBytes!) {
      throw const StorageFailure(
        'This file exceeds the destination filesystem file-size limit (for example FAT32).',
      );
    }
  }

  Future<int?> size(String path) async {
    if (path.startsWith('content:')) {
      try {
        final value = await channel.invokeMapMethod<String, dynamic>(
          'mediaInfo',
          path,
        );
        return value?['size'] as int?;
      } catch (_) {
        return null;
      }
    }
    final file = File(path);
    return await file.exists() ? await file.length() : null;
  }

  Future<void> delete(String path, String? ownedName) async {
    if (path.startsWith('content:')) {
      if (ownedName == null || !ownedName.startsWith('tv-download-')) {
        throw const StorageFailure(
          'Cannot verify ownership of this media file.',
        );
      }
      final removed = await channel.invokeMethod<bool>('deleteMedia', {
        'uri': path,
        'name': ownedName,
      });
      if (removed != true) {
        throw const StorageFailure(
          'File could not be removed. Reconnect storage and check permissions.',
        );
      }
    } else {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
  }
}
