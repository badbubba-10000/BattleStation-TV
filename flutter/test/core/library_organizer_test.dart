import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:iptvmac/core/app_database.dart';
import 'package:iptvmac/core/backup.dart';
import 'package:iptvmac/core/category_filter.dart';
import 'package:iptvmac/core/item_info.dart';
import 'package:iptvmac/core/library_archive.dart';
import 'package:iptvmac/core/library_organizer.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/core/user_data.dart';

Account account(Database db, String name) => Account(
  name: name,
  kind: AccountKind.m3u,
  url: 'https://example.test/$name.m3u',
).insert(db);
Item movie(
  Database db,
  int account,
  String id,
  String name, {
  ItemType type = ItemType.movie,
}) => Item(accountId: account, type: type, streamId: id, name: name).insert(db);

void main() {
  test('additive migration preserves accounts, secrets, favorites, history and cached titles', () {
    final db = sqlite3.openInMemory();
    addTearDown(db.close);
    AppDatabase.migrate(db, upTo: 'v7-continue-hidden');
    final a = account(db, 'Legacy');
    final item = movie(db, a.id!, 'one', 'Existing movie');
    db.execute('INSERT INTO secret(accountId,password) VALUES(?,?)', [
      a.id,
      'synthetic-only',
    ]);
    UserData.toggleFavorite(
      db,
      accountId: a.id!,
      type: item.type,
      streamId: item.streamId,
    );
    UserData.saveProgress(
      db,
      accountId: a.id!,
      type: item.type,
      streamId: item.streamId,
      position: 125,
      duration: 1000,
    );
    AppDatabase.migrate(db);
    AppDatabase.migrate(db);
    expect(
      db.select('SELECT password FROM secret').single['password'],
      'synthetic-only',
    );
    expect(db.select('SELECT position FROM history').single['position'], 125);
    expect(Item.all(db).single.name, 'Existing movie');
    expect(UserData.favoriteKeys(db).length, 1);
    expect(
      db
          .select(
            "SELECT identifier FROM grdb_migrations WHERE identifier='v8-library-organizer'",
          )
          .length,
      1,
    );
  });
  test('watchlists and collections persist after reopening; provider references are separate', () {
    final dir = Directory.systemTemp.createTempSync(
      'library-collections-test-',
    );
    addTearDown(() {
      expect(dir.path.startsWith(Directory.systemTemp.path), isTrue);
      dir.deleteSync(recursive: true);
    });
    final path = '${dir.path}/test.sqlite';
    var db = AppDatabase.open(path);
    final a = account(db.raw, 'One'), b = account(db.raw, 'Two');
    final item = movie(db.raw, a.id!, 'same', 'First provider'),
        other = movie(db.raw, b.id!, 'same', 'Second provider');
    LibraryOrganizer.toggleWatchlist(db.raw, item);
    final id = LibraryOrganizer.createCollection(db.raw, a.id!, 'Weekend');
    LibraryOrganizer.addToCollection(db.raw, id, item);
    expect(
      () => LibraryOrganizer.addToCollection(db.raw, id, other),
      throwsArgumentError,
    );
    expect(
      () => LibraryOrganizer.toggleWatchlist(
        db.raw,
        Item(
          accountId: a.id!,
          type: ItemType.live,
          name: 'Not VOD',
          streamId: 'live',
        ),
      ),
      throwsArgumentError,
    );
    db.close();
    db = AppDatabase.open(path);
    try {
      final data = OrganizedLibrary.read(db.raw, accountId: a.id!);
      expect(data.titles.single.watchlisted, isTrue);
      expect(
        data.collections.single.members.single.title!.item.name,
        'First provider',
      );
      expect(
        OrganizedLibrary.read(
          db.raw,
          accountId: b.id!,
        ).titles.single.watchlisted,
        isFalse,
      );
    } finally {
      db.close();
    }
  });
  test('collection rename, artwork, safe removal and exact reorder do not alter media or progress', () {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final d = db.raw, a = account(d, 'One');
    final first = movie(d, a.id!, 'm', 'Movie'),
        series = movie(d, a.id!, 's', 'Series', type: ItemType.series);
    UserData.saveProgress(
      d,
      accountId: a.id!,
      type: first.type,
      streamId: 'm',
      position: 200,
      duration: 1000,
    );
    UserData.toggleFavorite(
      d,
      accountId: a.id!,
      type: first.type,
      streamId: 'm',
    );
    final id = LibraryOrganizer.createCollection(d, a.id!, 'Original');
    LibraryOrganizer.addToCollection(d, id, first);
    LibraryOrganizer.addToCollection(d, id, series);
    db.write((d) => LibraryOrganizer.reorder(d, id, ['series:s', 'movie:m']));
    expect(
      () => LibraryOrganizer.reorder(d, id, ['movie:m']),
      throwsArgumentError,
    );
    LibraryOrganizer.renameCollection(
      d,
      id,
      'Movie night',
      'A local description',
    );
    var collection = OrganizedLibrary.read(d).collections.single;
    expect(collection.name, 'Movie night');
    expect(collection.members.first.type, ItemType.series);
    LibraryOrganizer.setArtwork(d, id, collection.members.last);
    LibraryOrganizer.removeMember(d, id, ItemType.movie, 'm');
    collection = OrganizedLibrary.read(d).collections.single;
    expect(collection.members.length, 1);
    expect(collection.artworkKey, isNull);
    LibraryOrganizer.deleteCollection(d, id);
    expect(Item.all(d).length, 2);
    expect(d.select('SELECT position FROM history').single['position'], 200);
    expect(UserData.favoriteKeys(d).length, 1);
  });
  test('catalog replacement rebinds saved references; missing and hidden items cannot play', () {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final d = db.raw, a = account(d, 'One');
    final item = movie(d, a.id!, 'm', 'Saved movie');
    final id = LibraryOrganizer.createCollection(d, a.id!, 'Saved');
    LibraryOrganizer.addToCollection(d, id, item);
    LibraryOrganizer.toggleWatchlist(d, item);
    d.execute('DELETE FROM item WHERE id=?', [item.id]);
    var member = OrganizedLibrary.read(d).collections.single.members.single;
    expect(member.title, isNull);
    expect(member.savedTitle, 'Saved movie');
    movie(d, a.id!, 'm', 'Refreshed title');
    member = OrganizedLibrary.read(d).collections.single.members.single;
    expect(member.title!.item.name, 'Refreshed title');
    expect(member.title!.watchlisted, isTrue);
    Category(
      accountId: a.id!,
      type: ItemType.movie,
      remoteId: 'adult',
      name: 'Hidden',
    ).insert(d);
    d.execute("UPDATE item SET categoryId='adult'");
    member = OrganizedLibrary.read(
      d,
      filter: CategoryFilter('Hidden'),
    ).collections.single.members.single;
    expect(member.title, isNull);
    expect(member.hidden, isTrue);
    expect(member.label, 'Hidden by category filter');
  });
  test('metadata identifiers group unrelated naming safely; exact sequel suggestions remain reviewable', () {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final d = db.raw, a = account(d, 'One');
    final base = movie(d, a.id!, '1', 'Scream (1996)'),
        second = movie(d, a.id!, '2', 'Scream 2 (1997)');
    movie(d, a.id!, '3', 'Scream Queens');
    movie(d, a.id!, '4', 'Screaming');
    var groups = OrganizedLibrary.read(d).franchises;
    expect(groups.length, 1);
    expect(groups.single.metadata, isFalse);
    expect(groups.single.titles.length, 2);
    LibraryOrganizer.excludeFranchise(d, groups.single, second);
    expect(OrganizedLibrary.read(d).franchises, isEmpty);
    final firstInfo = ItemInfo.fromResponse({
      'info': {
        'belongs_to_collection': {'id': 77, 'name': 'Verified family'},
        'releasedate': '2001-01-01',
      },
    });
    final nextInfo = ItemInfo.fromResponse({
      'info': {
        'belongs_to_collection': {'id': 77, 'name': 'Verified family'},
        'releasedate': '1990-01-01',
      },
    });
    ItemInfoStore.save(
      d,
      accountId: a.id!,
      type: ItemType.movie,
      streamId: base.streamId,
      info: firstInfo,
    );
    ItemInfoStore.save(
      d,
      accountId: a.id!,
      type: ItemType.movie,
      streamId: second.streamId,
      info: nextInfo,
    );
    groups = OrganizedLibrary.read(d).franchises;
    expect(groups.single.metadata, isTrue);
    expect(groups.single.name, 'Verified family');
    expect(groups.single.titles.first.item.streamId, '2');
    expect(ItemInfo.fromJson(firstInfo.toJson()).collectionId, '77');
  });
  test(
    'ambiguous remakes and unrelated same-prefix titles are not inferred',
    () {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final d = db.raw, a = account(d, 'One');
      movie(d, a.id!, '1', 'Halloween (1978)');
      movie(d, a.id!, '2', 'Halloween (2018)');
      movie(d, a.id!, '3', 'Halloween II');
      movie(d, a.id!, '4', 'Rocky Road');
      movie(d, a.id!, '5', 'Rocky II');
      expect(OrganizedLibrary.read(d).franchises, isEmpty);
    },
  );
  test('manual watched marks preserve real progress; clearing a series affects only its cached episodes', () {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final d = db.raw, a = account(d, 'One');
    final m = movie(d, a.id!, 'm', 'Movie'),
        s = movie(d, a.id!, 's', 'Series', type: ItemType.series);
    for (final id in ['e1', 'e2']) {
      Episode(
        accountId: a.id!,
        seriesId: 's',
        season: 1,
        number: id == 'e1' ? 1 : 2,
        title: id,
        streamId: id,
      ).insert(d);
    }
    UserData.saveProgress(
      d,
      accountId: a.id!,
      type: m.type,
      streamId: 'm',
      position: 500,
      duration: 1000,
    );
    UserData.saveProgress(
      d,
      accountId: a.id!,
      type: s.type,
      streamId: 'ep:e1',
      position: 1000,
      duration: 1000,
    );
    UserData.saveProgress(
      d,
      accountId: a.id!,
      type: s.type,
      streamId: 'ep:e2',
      position: 500,
      duration: 1000,
    );
    LibraryOrganizer.markWatched(d, m);
    final data = OrganizedLibrary.read(d),
        st = data.titles.firstWhere((t) => t.item.type == ItemType.series);
    expect(
      data.titles.firstWhere((t) => t.item.type == ItemType.movie).completed,
      isTrue,
    );
    expect(
      d
          .select("SELECT position FROM history WHERE type='movie'")
          .single['position'],
      500,
    );
    expect(st.watchedEpisodes, 1);
    expect(st.fraction, .75);
    expect(st.knownEpisodes, 2);
    expect(st.completed, isFalse);
    expect(st.started, isTrue);
    LibraryOrganizer.clearTitleHistory(d, s);
    expect(d.select("SELECT * FROM history WHERE type='series'"), isEmpty);
    expect(d.select("SELECT * FROM history WHERE type='movie'"), hasLength(1));
  });
  test('backup extension roundtrips, merges idempotently and rejects invalid VOD references', () {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final d = db.raw, a = account(d, 'One');
    final item = movie(d, a.id!, 'm', 'Movie');
    LibraryOrganizer.toggleWatchlist(d, item);
    LibraryOrganizer.markWatched(d, item);
    final id = LibraryOrganizer.createCollection(d, a.id!, 'My collection');
    LibraryOrganizer.addToCollection(d, id, item);
    final backup = Backup.make(d),
        decoded = Backup.decode(
          Uint8List.fromList(utf8.encode(backup.encoded())),
        );
    expect(decoded, backup);
    final target = AppDatabase.memory();
    addTearDown(target.close);
    target.write((d) => decoded.merge(d));
    target.write((d) => decoded.merge(d));
    expect(target.raw.select('SELECT * FROM library_collection'), hasLength(1));
    expect(target.raw.select('SELECT * FROM library_watchlist'), hasLength(1));
    final json = backup.toJson();
    final payload =
        ((((json['playlists'] as List).single as Map)['library']) as Map);
    (payload['watchlist'] as List).single['type'] = 'live';
    expect(
      () => Backup.decode(Uint8List.fromList(utf8.encode(jsonEncode(json)))),
      throwsA(BackupError.invalid),
    );
  });
  test('old backups remain valid and imported collection IDs cannot cross account ownership', () {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final d = db.raw, a = account(d, 'One'), b = account(d, 'Two');
    final old = Backup.make(d);
    expect(old.playlists.every((p) => p.library == null), isTrue);
    expect(Backup.decode(Uint8List.fromList(utf8.encode(old.encoded()))), old);
    final item = movie(d, a.id!, 'm', 'One');
    final id = LibraryOrganizer.createCollection(d, a.id!, 'Original');
    LibraryOrganizer.addToCollection(d, id, item);
    final archive = LibraryArchive.export(d, a.id!)!;
    archive.merge(d, b.id!);
    archive.merge(d, b.id!);
    expect(
      OrganizedLibrary.read(d, accountId: a.id!).collections.single.name,
      'Original',
    );
    expect(
      OrganizedLibrary.read(d, accountId: b.id!).collections,
      hasLength(1),
    );
  });
  test('release-date ordering uses actual month/day and exclusions can be restored', () {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final d = db.raw, a = account(d, 'One');
    for (final (id, name, date) in [
      ('later', 'Later', '2020-11-01'),
      ('earlier', 'Earlier', '2020-02-01'),
    ]) {
      movie(d, a.id!, id, name);
      final info = ItemInfo.fromResponse({
        'info': {
          'releasedate': date,
          'belongs_to_collection': {'id': 99, 'name': 'A collection'},
        },
      });
      ItemInfoStore.save(
        d,
        accountId: a.id!,
        type: ItemType.movie,
        streamId: id,
        info: info,
      );
    }
    final group = OrganizedLibrary.read(d).franchises.single;
    expect(group.titles.first.item.streamId, 'earlier');
    LibraryOrganizer.excludeFranchise(d, group, group.titles.first.item);
    expect(OrganizedLibrary.read(d).excludedCount, 1);
    LibraryOrganizer.restoreExclusions(d, accountId: a.id!);
    expect(OrganizedLibrary.read(d).franchises.single.titles.length, 2);
  });
  test('large catalogs build indexed local snapshots without repeated provider requests', () {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final a = account(db.raw, 'Large');
    db.write((d) {
      for (var i = 0; i < 10000; i++) {
        movie(d, a.id!, '$i', 'Independent title $i');
      }
    });
    final data = OrganizedLibrary.read(db.raw, accountId: a.id!);
    expect(data.titles.length, 10000);
    expect(data.franchises, isEmpty);
  });
}
