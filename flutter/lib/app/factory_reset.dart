import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iptvmac/core/app_database.dart';
import 'package:iptvmac/bstv/cloud_sync_service.dart';

/// Reset only the edition's known data. Never recursively delete user folders.
class FactoryReset {
  static const markerName = 'factory-reset.pending';
  static Future<void> Function(bool keepAccounts)? request;

  static Future<void> queue(Directory support, bool keepAccounts) async {
    final file = File('${support.path}/$markerName');
    if (await file.exists()) throw StateError('A reset is already pending.');
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(
      keepAccounts ? 'keep-v1' : 'all-v1',
      flush: true,
    );
    await temporary.rename(file.path);
  }

  /// Called before opening any long-lived database or background worker.
  /// The marker survives a failure so reopening retries the same operation.
  static Future<bool> applyPending(
    Directory support,
    SharedPreferences prefs, {
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) async {
    final marker = File('${support.path}/$markerName');
    if (!await marker.exists()) return false;
    final mode = await marker.readAsString();
    if (mode != 'keep-v1' && mode != 'all-v1') {
      throw const FormatException('Unknown pending reset format.');
    }
    final keep = mode == 'keep-v1';
    final all = await storage.readAll();
    for (final key in all.keys) {
      if (key.startsWith('cloud.${CloudSyncConfig.appId}.v1.') ||
          key.startsWith('bstv.guide.') ||
          (!keep && key.startsWith('bstv.password.'))) {
        await storage.delete(key: key);
      }
    }
    final dbPath = '${support.path}/iptv.sqlite';
    if (keep && await File(dbPath).exists()) {
      final db = AppDatabase.open(dbPath);
      try {
        db.raw.execute('PRAGMA secure_delete=ON');
        db.write((d) {
          for (final table in [
            'entertainment_record',
            'favorite',
            'history',
            'library_collection_entry',
            'library_collection',
            'library_watchlist',
            'library_watched',
            'library_franchise_exclusion',
            'continue_hidden',
            'series_prefs',
            'series_marks',
            'item_info',
            'episode',
            'item',
            'category',
          ]) {
            d.execute('DELETE FROM "$table"');
          }
        });
        db.raw.execute('PRAGMA wal_checkpoint(TRUNCATE)');
      } finally {
        db.close();
      }
    }
    Future<void> remove(String name) async {
      final f = File('${support.path}/$name');
      if (await f.exists()) await f.delete();
    }

    for (final database in ['bstv-features.sqlite', if (!keep) 'iptv.sqlite']) {
      for (final suffix in ['', '-wal', '-shm', '-journal']) {
        await remove('$database$suffix');
      }
    }
    for (final name in ['downloads.json', 'download-destinations.json']) {
      await remove(name);
    }
    // The application preference store is edition-specific. Backups and media
    // are intentionally not touched, including old migration recovery copies.
    if (!await prefs.clear()) throw StateError('Could not clear preferences.');
    await marker.delete();
    return true;
  }
}
