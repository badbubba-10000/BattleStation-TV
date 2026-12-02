import 'entertainment_evolution.dart';

import 'dart:convert';
import 'dart:math';

import 'package:sqlite3/sqlite3.dart';

import 'category_filter.dart';
import 'item_info.dart';
import 'models.dart';
import 'natural_sort.dart';

String libraryKey(Item item) =>
    '${item.accountId}:${item.type.name}:${item.streamId}';

class LibraryTitle {
  LibraryTitle(this.item, {this.info, this.watchlisted = false});
  final Item item;
  final ItemInfo? info;
  final bool watchlisted;
  bool manuallyWatched = false;
  bool? watchedOverride;
  bool useRatingOverride = false;
  double? ratingOverride;
  double fraction = 0;
  int knownEpisodes = 0, watchedEpisodes = 0;
  DateTime? lastWatched;
  bool get completed =>
      watchedOverride ??
      (manuallyWatched ||
          (item.type == ItemType.series
              ? knownEpisodes > 0
                    ? watchedEpisodes >= knownEpisodes
                    : fraction > .95
              : fraction > .95));
  bool get started => lastWatched != null;
  String get key => libraryKey(item);
  int? get year => info?.year;
  String? get releaseOrder {
    final date = info?.releaseDate;
    if (date != null &&
        RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) &&
        DateTime.tryParse(date) != null) {
      return date;
    }
    return year?.toString();
  }

  double? get rating {
    if (useRatingOverride) return ratingOverride;
    final value = info?.rating ?? double.tryParse(item.rating ?? '');
    return value != null && value > 0 && value <= 10 ? value : null;
  }

  String get progressLabel => manuallyWatched
      ? 'Marked watched locally'
      : item.type == ItemType.series && knownEpisodes > 0
      ? '$watchedEpisodes / $knownEpisodes cached episodes watched'
      : completed
      ? 'Watched'
      : started
      ? '${(fraction * 100).round()}% watched'
      : 'Unwatched';
}

class CollectionMember {
  const CollectionMember(
    this.type,
    this.streamId,
    this.savedTitle,
    this.title, {
    this.hidden = false,
  });
  final ItemType type;
  final String streamId, savedTitle;
  final LibraryTitle? title;
  final bool hidden;
  String get key => '${type.name}:$streamId';
  String get label =>
      hidden ? 'Hidden by category filter' : title?.item.name ?? savedTitle;
}

class MediaCollection {
  const MediaCollection({
    required this.id,
    required this.accountId,
    required this.name,
    required this.description,
    required this.members,
    this.artworkKey,
  });
  final String id, name, description;
  final int accountId;
  final List<CollectionMember> members;
  final String? artworkKey;
  List<LibraryTitle> get available =>
      members.map((m) => m.title).nonNulls.toList();
  LibraryTitle? get artwork =>
      members.where((m) => m.key == artworkKey).firstOrNull?.title ??
      available.firstOrNull;
}

class FranchiseGroup {
  const FranchiseGroup(
    this.id,
    this.accountId,
    this.name,
    this.titles, {
    required this.metadata,
  });
  final String id, name;
  final int accountId;
  final List<LibraryTitle> titles;
  final bool metadata;
  String get description => metadata
      ? 'Collection association supplied in cached provider metadata.'
      : 'Sequel-title suggestion. Review these associations; similar titles do not establish a franchise.';
}

/// One indexed snapshot per local-library change, not per theme or widget rebuild.
class OrganizedLibrary {
  OrganizedLibrary(
    this.titles,
    this.collections,
    this.franchises, {
    this.excludedCount = 0,
  });
  final int excludedCount;
  final List<LibraryTitle> titles;
  final List<MediaCollection> collections;
  final List<FranchiseGroup> franchises;
  Map<String, LibraryTitle> get byKey => {for (final t in titles) t.key: t};

  static OrganizedLibrary read(
    Database db, {
    int? accountId,
    CategoryFilter? filter,
  }) {
    final items = Item.fromRows(
      db.select(
        "SELECT * FROM item WHERE type IN ('movie','series') AND (? IS NULL OR accountId=?) ORDER BY id",
        [accountId, accountId],
      ),
    );
    final allKeys = {for (final item in items) libraryKey(item)};
    final visible = filter?.visible(items, db) ?? items;
    final info = <String, ItemInfo>{};
    final episodeFractions = <String, double>{};
    for (final row in db.select(
      "SELECT accountId,type,streamId,json FROM item_info WHERE type IN ('movie','series') AND (? IS NULL OR accountId=?)",
      [accountId, accountId],
    )) {
      try {
        info['${row['accountId']}:${row['type']}:${row['streamId']}'] =
            ItemInfo.fromJson(
              jsonDecode(row['json'] as String) as Map<String, dynamic>,
            );
      } catch (_) {
        /* A corrupt cache entry must not hide the user's library. */
      }
    }
    final watchlist = {
      for (final r in db.select(
        'SELECT accountId,type,streamId FROM library_watchlist WHERE (? IS NULL OR accountId=?)',
        [accountId, accountId],
      ))
        '${r['accountId']}:${r['type']}:${r['streamId']}',
    };
    final overrides = EntertainmentStore(db).all('metadata');
    final titles = [
      for (final item in visible)
        LibraryTitle(
          item,
          info: ItemInfo.fromJson({
            ...?info[libraryKey(item)]?.toJson(),
            ...?overrides[libraryKey(item)],
          }),
          watchlisted: watchlist.contains(libraryKey(item)),
        ),
    ];
    final titleFlags = EntertainmentStore(db).all('title');
    final ratingPolicy = EntertainmentStore(db).settings;
    for (final title in titles) {
      title.useRatingOverride = true;
      title.ratingOverride = EntertainmentStore(db)
          .rating(title.item, title.info, policy: ratingPolicy);
    }
    for (final title in titles) {
      title.watchedOverride =
          titleFlags[title.key]?['watchedOverride'] as bool?;
    }
    final byKey = {for (final title in titles) title.key: title};
    for (final row in db.select(
      'SELECT accountId,seriesId,COUNT(*) count FROM episode WHERE (? IS NULL OR accountId=?) GROUP BY accountId,seriesId',
      [accountId, accountId],
    )) {
      byKey['${row['accountId']}:series:${row['seriesId']}']?.knownEpisodes =
          row['count'] as int;
    }
    for (final row in db.select(
      '''
      SELECT h.*,e.seriesId FROM history h LEFT JOIN episode e
        ON h.type='series' AND substr(h.streamId,1,3)='ep:' AND e.accountId=h.accountId AND e.streamId=substr(h.streamId,4)
      WHERE h.type IN ('movie','series') AND (? IS NULL OR h.accountId=?)
    ''',
      [accountId, accountId],
    )) {
      final title =
          byKey['${row['accountId']}:${row['type']}:${row['seriesId'] ?? row['streamId']}'];
      if (title == null) continue;
      final position = (row['position'] as num).toDouble(),
          duration = (row['duration'] as num).toDouble();
      if (!position.isFinite ||
          !duration.isFinite ||
          duration <= 0 ||
          position < 5) {
        continue;
      }
      final fraction = (position / duration).clamp(0.0, 1.0);
      final date = DateTime.tryParse(
        '${row['updated']}'.replaceFirst(' ', 'T'),
      );
      if (date != null &&
          (title.lastWatched == null || date.isAfter(title.lastWatched!))) {
        title.lastWatched = date;
      }
      if (row['seriesId'] != null) {
        episodeFractions[title.key] =
            (episodeFractions[title.key] ?? 0) + fraction;
        if (fraction > .95) title.watchedEpisodes++;
      } else {
        title.fraction = fraction;
      }
    }
    for (final title in titles.where((t) => t.knownEpisodes > 0)) {
      title.fraction =
          ((episodeFractions[title.key] ?? 0) / title.knownEpisodes).clamp(
            0.0,
            1.0,
          );
    }
    for (final r in db.select(
      'SELECT accountId,type,streamId FROM library_watched WHERE (? IS NULL OR accountId=?)',
      [accountId, accountId],
    )) {
      byKey['${r['accountId']}:${r['type']}:${r['streamId']}']
              ?.manuallyWatched =
          true;
    }
    final members = <String, List<CollectionMember>>{};
    for (final r in db.select(
      '''SELECT e.*,c.accountId FROM library_collection_entry e JOIN library_collection c ON c.id=e.collectionId
        WHERE (? IS NULL OR c.accountId=?) ORDER BY e.position,e.rowid''',
      [accountId, accountId],
    )) {
      final key = '${r['accountId']}:${r['type']}:${r['streamId']}';
      final type = ItemType.parse(r['type']);
      if (type == null || type == ItemType.live) continue;
      (members[r['collectionId'] as String] ??= []).add(
        CollectionMember(
          type,
          r['streamId'] as String,
          r['title'] as String,
          byKey[key],
          hidden: allKeys.contains(key) && !byKey.containsKey(key),
        ),
      );
    }
    final collections = [
      for (final r in db.select(
        'SELECT * FROM library_collection WHERE (? IS NULL OR accountId=?) ORDER BY name COLLATE NOCASE,id',
        [accountId, accountId],
      ))
        MediaCollection(
          id: r['id'] as String,
          accountId: r['accountId'] as int,
          name: r['name'] as String,
          description: r['description'] as String,
          members: members[r['id']] ?? [],
          artworkKey: r['artworkKey'] as String?,
        ),
    ];
    final exclusions = {
      for (final r in db.select(
        'SELECT * FROM library_franchise_exclusion WHERE (? IS NULL OR accountId=?)',
        [accountId, accountId],
      ))
        '${r['accountId']}|${r['groupId']}|${r['streamId']}',
    };
    return OrganizedLibrary(
      titles,
      collections,
      FranchiseMatcher.group(titles, exclusions),
      excludedCount: exclusions.length,
    );
  }
}

/// No remote discovery, artwork download or matching work on every frame.
/// Provider collection IDs are authoritative associations; numeric-title groups
/// remain explicitly reviewable suggestions and require an exact base title.
abstract final class FranchiseMatcher {
  static String normalize(String name) => name
      .toLowerCase()
      .replaceFirst(RegExp(r'^\s*[a-z]{2,3}\s*[-|:]\s*'), '')
      .replaceFirst(RegExp(r'\s*\((?:19|20)\d{2}\)\s*$'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  static List<FranchiseGroup> group(
    List<LibraryTitle> titles,
    Set<String> exclusions,
  ) {
    final groups = <String, List<LibraryTitle>>{},
        names = <String, String>{},
        metadata = <String>{};
    final movies = titles.where((t) => t.item.type == ItemType.movie).toList();
    final byName = <String, List<LibraryTitle>>{};
    for (final title in movies) {
      (byName['${title.item.accountId}|${normalize(title.item.name)}'] ??= [])
          .add(title);
      final id = title.info?.collectionId, name = title.info?.collectionName;
      if (id == null || name == null) continue;
      final key = '${title.item.accountId}|metadata:$id';
      if (exclusions.contains('$key|${title.item.streamId}')) continue;
      (groups[key] ??= []).add(title);
      names[key] = name;
      metadata.add(key);
    }
    final sequel = RegExp(
      r'^(.{3,100}?)\s+(?:(?:chapter|part)\s+)?([2-9]|[1-4]\d|50|ii|iii|iv|v|vi|vii|viii|ix|x)(?:\s*[:\-].*)?$',
    );
    for (final title in movies.where((t) => t.info?.collectionId == null)) {
      final match = sequel.firstMatch(
        normalize(title.item.name)
            .replaceAll(': chapter ', ' chapter ')
            .replaceAll(': part ', ' part '),
      );
      if (match == null) continue;
      final base = match.group(1)!,
          candidates = byName['${title.item.accountId}|$base'];
      // Ambiguous remakes/duplicates are not automatically assigned a base.
      if (candidates == null ||
          candidates.length != 1 ||
          candidates.first.info?.collectionId != null) {
        continue;
      }
      final key = '${title.item.accountId}|title:$base';
      final list = groups.putIfAbsent(key, () => []);
      for (final item in [candidates.first, title]) {
        if (!exclusions.contains('$key|${item.item.streamId}') &&
            !list.contains(item)) {
          list.add(item);
        }
      }
      names[key] = candidates.first.info?.title ?? candidates.first.item.name;
    }
    return [
      for (final e in groups.entries)
        if (e.value.length > 1)
          FranchiseGroup(
            e.key.substring(e.key.indexOf('|') + 1),
            e.value.first.item.accountId,
            names[e.key]!,
            e.value..sort(
              (a, b) => (a.releaseOrder ?? '9999-12-31').compareTo(
                b.releaseOrder ?? '9999-12-31',
              ),
            ),
            metadata: metadata.contains(e.key),
          ),
    ]..sort((a, b) => compareNames(a.name, b.name));
  }
}

abstract final class LibraryOrganizer {
  static String _now() => DateTime.now().toUtc().toIso8601String();
  static String _id() => List.generate(
    16,
    (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  static void _vod(Item item) {
    if (item.type == ItemType.live) {
      throw ArgumentError('Only movies and series belong in collections.');
    }
  }

  static String _name(String name) {
    final clean = name.trim();
    if (clean.isEmpty || clean.length > 120 || clean.runes.any((r) => r < 32)) {
      throw const FormatException('Use a collection name of 1–120 characters.');
    }
    return clean;
  }

  static bool isWatchlisted(Database db, Item item) => db.select(
    'SELECT 1 FROM library_watchlist WHERE accountId=? AND type=? AND streamId=?',
    [item.accountId, item.type.name, item.streamId],
  ).isNotEmpty;
  static void toggleWatchlist(Database db, Item item) {
    _vod(item);
    if (isWatchlisted(db, item)) {
      db.execute(
        'DELETE FROM library_watchlist WHERE accountId=? AND type=? AND streamId=?',
        [item.accountId, item.type.name, item.streamId],
      );
    } else {
      db.execute(
        'INSERT INTO library_watchlist(accountId,type,streamId,added) VALUES(?,?,?,?)',
        [item.accountId, item.type.name, item.streamId, _now()],
      );
    }
  }

  static String createCollection(
    Database db,
    int accountId,
    String name, {
    String description = '',
  }) {
    final id = _id();
    if (description.length > 2000) {
      throw const FormatException('Description is too long.');
    }
    db.execute(
      'INSERT INTO library_collection(id,accountId,name,description,updated) VALUES(?,?,?,?,?)',
      [id, accountId, _name(name), description.trim(), _now()],
    );
    return id;
  }

  static void renameCollection(
    Database db,
    String id,
    String name,
    String description,
  ) {
    if (description.length > 2000) {
      throw const FormatException('Description is too long.');
    }
    db.execute(
      'UPDATE library_collection SET name=?,description=?,updated=? WHERE id=?',
      [_name(name), description.trim(), _now(), id],
    );
  }

  static void addToCollection(Database db, String id, Item item) {
    _vod(item);
    final savedName = StringBuffer();
    for (final rune in item.name.runes) {
      if (savedName.length + (rune > 0xffff ? 2 : 1) > 500) break;
      savedName.writeCharCode(rune);
    }
    final owner = db.select(
      'SELECT accountId FROM library_collection WHERE id=?',
      [id],
    );
    if (owner.isEmpty || owner.first['accountId'] != item.accountId) {
      throw ArgumentError('Collections are separated by provider account.');
    }
    db.execute(
      'INSERT OR IGNORE INTO library_collection_entry(collectionId,type,streamId,title,position) VALUES(?,?,?,?,COALESCE((SELECT MAX(position)+1 FROM library_collection_entry WHERE collectionId=?),0))',
      [id, item.type.name, item.streamId, savedName.toString(), id],
    );
    db.execute('UPDATE library_collection SET updated=? WHERE id=?', [
      _now(),
      id,
    ]);
  }

  static void removeMember(
    Database db,
    String id,
    ItemType type,
    String streamId,
  ) {
    db.execute(
      'DELETE FROM library_collection_entry WHERE collectionId=? AND type=? AND streamId=?',
      [id, type.name, streamId],
    );
    db.execute(
      'UPDATE library_collection SET artworkKey=CASE WHEN artworkKey=? THEN NULL ELSE artworkKey END,updated=? WHERE id=?',
      ['${type.name}:$streamId', _now(), id],
    );
  }

  static void deleteCollection(Database db, String id) =>
      db.execute('DELETE FROM library_collection WHERE id=?', [id]);
  static void reorder(Database db, String id, List<String> keys) {
    final old = {
      for (final r in db.select(
        'SELECT type,streamId FROM library_collection_entry WHERE collectionId=?',
        [id],
      ))
        '${r['type']}:${r['streamId']}',
    };
    if (keys.length != old.length ||
        keys.toSet().length != keys.length ||
        !old.containsAll(keys)) {
      throw ArgumentError('Order must contain every saved entry exactly once.');
    }
    for (final (i, key) in keys.indexed) {
      final colon = key.indexOf(':');
      db.execute(
        'UPDATE library_collection_entry SET position=? WHERE collectionId=? AND type=? AND streamId=?',
        [i, id, key.substring(0, colon), key.substring(colon + 1)],
      );
    }
    db.execute('UPDATE library_collection SET updated=? WHERE id=?', [
      _now(),
      id,
    ]);
  }

  static void setArtwork(Database db, String id, CollectionMember member) {
    if (member.title == null) throw ArgumentError('Choose an available title.');
    if (db.select(
      'SELECT 1 FROM library_collection_entry WHERE collectionId=? AND type=? AND streamId=?',
      [id, member.type.name, member.streamId],
    ).isEmpty) {
      throw ArgumentError('Title is not in this collection.');
    }
    db.execute(
      'UPDATE library_collection SET artworkKey=?,updated=? WHERE id=?',
      [member.key, _now(), id],
    );
  }

  static void excludeFranchise(Database db, FranchiseGroup group, Item item) {
    if (item.accountId != group.accountId ||
        !group.titles.any((t) => t.key == libraryKey(item))) {
      throw ArgumentError('Title is not in this group.');
    }
    db.execute(
      'INSERT OR IGNORE INTO library_franchise_exclusion(accountId,groupId,streamId) VALUES(?,?,?)',
      [item.accountId, group.id, item.streamId],
    );
  }

  static void restoreExclusions(Database db, {int? accountId}) => db.execute(
    'DELETE FROM library_franchise_exclusion WHERE (? IS NULL OR accountId=?)',
    [accountId, accountId],
  );

  static void markWatched(Database db, Item item) {
    _vod(item);
    db.execute(
      'INSERT OR REPLACE INTO library_watched(accountId,type,streamId,at) VALUES(?,?,?,?)',
      [item.accountId, item.type.name, item.streamId, _now()],
    );
  }

  static Set<String> watchedKeys(Database db) => {
    for (final r in db.select(
      'SELECT accountId,type,streamId FROM library_watched',
    ))
      '${r['accountId']}:${r['type']}:${r['streamId']}',
  };
  static void clearTitleHistory(Database db, Item item) {
    _vod(item);
    if (item.type == ItemType.series) {
      db.execute(
        "DELETE FROM history WHERE accountId=? AND type='series' AND streamId IN (SELECT 'ep:'||streamId FROM episode WHERE accountId=? AND seriesId=?)",
        [item.accountId, item.accountId, item.streamId],
      );
    }
    for (final table in ['history', 'library_watched', 'continue_hidden']) {
      db.execute(
        'DELETE FROM $table WHERE accountId=? AND type=? AND streamId=?',
        [item.accountId, item.type.name, item.streamId],
      );
    }
  }
}
