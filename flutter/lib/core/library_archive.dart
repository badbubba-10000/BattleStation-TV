import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

/// Optional, bounded extension to the existing local backup format. Contains
/// references and user organization only; no new provider URLs or credentials.
/// Import merges into the matched account and never deletes existing user data.
class LibraryArchive {
  LibraryArchive._(this.json);
  final Map<String, dynamic> json;

  static LibraryArchive? export(Database db, int accountId) {
    final watchlist = [
      for (final r in db.select(
        'SELECT type,streamId,added FROM library_watchlist WHERE accountId=? ORDER BY type,streamId',
        [accountId],
      ))
        Map<String, dynamic>.from(r),
    ];
    final watched = [
      for (final r in db.select(
        'SELECT type,streamId,at FROM library_watched WHERE accountId=? ORDER BY type,streamId',
        [accountId],
      ))
        Map<String, dynamic>.from(r),
    ];
    final excluded = [
      for (final r in db.select(
        'SELECT groupId,streamId FROM library_franchise_exclusion WHERE accountId=? ORDER BY groupId,streamId',
        [accountId],
      ))
        Map<String, dynamic>.from(r),
    ];
    final collections = [
      for (final r in db.select(
        'SELECT id,name,description,artworkKey,updated FROM library_collection WHERE accountId=? ORDER BY id',
        [accountId],
      ))
        {
          ...Map<String, dynamic>.from(r),
          'members': [
            for (final m in db.select(
              'SELECT type,streamId,title FROM library_collection_entry WHERE collectionId=? ORDER BY position,rowid',
              [r['id']],
            ))
              Map<String, dynamic>.from(m),
          ],
        },
    ];
    if (watchlist.isEmpty &&
        watched.isEmpty &&
        excluded.isEmpty &&
        collections.isEmpty) {
      return null;
    }
    return LibraryArchive.fromJson({
      'version': 1,
      'watchlist': watchlist,
      'watched': watched,
      'excluded': excluded,
      'collections': collections,
    });
  }

  factory LibraryArchive.fromJson(Object? value) {
    if (value is! Map || value['version'] != 1) {
      throw const FormatException('Unsupported library backup.');
    }
    String text(Object? v, int max, {bool empty = false}) {
      if (v is! String ||
          v.length > max ||
          (!empty && v.trim().isEmpty) ||
          v.runes.any((c) => c < 32 && c != 10 && c != 9)) {
        throw const FormatException('Invalid library backup text.');
      }
      return v;
    }

    String stamp(Object? v) {
      final s = text(v, 64);
      if (DateTime.tryParse(s) == null) {
        throw const FormatException('Invalid library backup date.');
      }
      return s;
    }

    Map<String, dynamic> ref(Object? v) {
      if (v is! Map || !['movie', 'series'].contains(v['type'])) {
        throw const FormatException(
          'Only movie and series references are supported.',
        );
      }
      return {'type': v['type'], 'streamId': text(v['streamId'], 2000)};
    }

    List<dynamic> list(String key, int max) {
      final a = value[key];
      if (a is! List || a.length > max) {
        throw const FormatException('Library backup limit exceeded.');
      }
      return a;
    }

    final watchlist = [
      for (final r in list('watchlist', 50000))
        {...ref(r), 'added': stamp(r['added'])},
    ];
    final watched = [
      for (final r in list('watched', 50000)) {...ref(r), 'at': stamp(r['at'])},
    ];
    final excluded = [
      for (final r in list('excluded', 10000))
        {
          'groupId': text(r['groupId'], 500),
          'streamId': text(r['streamId'], 2000),
        },
    ];
    var total = 0;
    final collections = <Map<String, dynamic>>[];
    final ids = <String>{};
    for (final c in list('collections', 1000)) {
      if (c is! Map || c['members'] is! List) {
        throw const FormatException('Invalid collection.');
      }
      final id = text(c['id'], 120);
      if (!RegExp(r'^[A-Za-z0-9:_-]+$').hasMatch(id) || !ids.add(id)) {
        throw const FormatException(
          'Duplicate or invalid collection identity.',
        );
      }
      final members = c['members'] as List;
      total += members.length;
      if (total > 50000) {
        throw const FormatException('Too many collection entries.');
      }
      final seen = <String>{};
      final normalized = <Map<String, dynamic>>[];
      for (final m in members) {
        final entry = ref(m), key = '${entry['type']}:${entry['streamId']}';
        if (!seen.add(key)) {
          throw const FormatException('Duplicate collection entry.');
        }
        normalized.add({...entry, 'title': text(m['title'], 500)});
      }
      final art = c['artworkKey'];
      if (art != null && (art is! String || !seen.contains(art))) {
        throw const FormatException('Unknown collection artwork reference.');
      }
      final name = text(c['name'], 120);
      if (name.runes.any((c) => c < 32)) {
        throw const FormatException('Invalid collection name.');
      }
      collections.add({
        'id': id,
        'name': name,
        'description': text(c['description'], 2000, empty: true),
        'artworkKey': art,
        'updated': stamp(c['updated']),
        'members': normalized,
      });
    }
    return LibraryArchive._({
      'version': 1,
      'watchlist': watchlist,
      'watched': watched,
      'excluded': excluded,
      'collections': collections,
    });
  }

  void merge(Database db, int accountId) {
    for (final r in json['watchlist'] as List) {
      db.execute(
        'INSERT OR IGNORE INTO library_watchlist(accountId,type,streamId,added) VALUES(?,?,?,?)',
        [accountId, r['type'], r['streamId'], r['added']],
      );
    }
    for (final r in json['watched'] as List) {
      db.execute(
        'INSERT OR IGNORE INTO library_watched(accountId,type,streamId,at) VALUES(?,?,?,?)',
        [accountId, r['type'], r['streamId'], r['at']],
      );
    }
    for (final r in json['excluded'] as List) {
      db.execute(
        'INSERT OR IGNORE INTO library_franchise_exclusion(accountId,groupId,streamId) VALUES(?,?,?)',
        [accountId, r['groupId'], r['streamId']],
      );
    }
    for (final c in json['collections'] as List) {
      var id = c['id'] as String;
      final owner = db.select(
        'SELECT accountId FROM library_collection WHERE id=?',
        [id],
      );
      if (owner.isNotEmpty && owner.first['accountId'] != accountId) {
        id = '$accountId:$id';
      }
      // A deterministic collision key must never overwrite another account.
      final collision = db.select(
        'SELECT accountId FROM library_collection WHERE id=?',
        [id],
      );
      if (collision.isNotEmpty && collision.first['accountId'] != accountId) {
        throw const FormatException(
          'Collection identity belongs to another account.',
        );
      }
      db.execute(
        '''INSERT INTO library_collection(id,accountId,name,description,artworkKey,updated) VALUES(?,?,?,?,?,?)
        ON CONFLICT(id) DO UPDATE SET name=excluded.name,description=excluded.description,artworkKey=excluded.artworkKey,updated=excluded.updated WHERE excluded.updated>library_collection.updated''',
        [
          id,
          accountId,
          c['name'],
          c['description'],
          c['artworkKey'],
          c['updated'],
        ],
      );
      for (final m in c['members'] as List) {
        db.execute(
          'INSERT OR IGNORE INTO library_collection_entry(collectionId,type,streamId,title,position) VALUES(?,?,?,?,COALESCE((SELECT MAX(position)+1 FROM library_collection_entry WHERE collectionId=?),0))',
          [id, m['type'], m['streamId'], m['title'], id],
        );
      }
    }
  }

  @override
  bool operator ==(Object other) =>
      other is LibraryArchive && jsonEncode(json) == jsonEncode(other.json);
  @override
  int get hashCode => jsonEncode(json).hashCode;
}
