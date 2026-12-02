import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/core/app_database.dart';
import 'package:iptvmac/core/entertainment_evolution.dart';
import 'package:iptvmac/core/category_filter.dart';
import 'package:iptvmac/core/item_info.dart';
import 'package:iptvmac/core/library_organizer.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/app/recovery_backup.dart';
import 'package:iptvmac/core/content_rating.dart';
import 'package:iptvmac/app/evolution_art_archive.dart';

import '../app/harness.dart';

void main() {
  test('only explicit provider ratings and technical facts are retained with their original scales', () {
    final info = ItemInfo.fromResponse({
      'info': {
        'rating_imdb': '8.1',
        'rotten_tomatoes_critic': 92,
        'rotten_tomatoes_audience': 85,
        'rating_tmdb': 'invalid',
        'video': {'codec_name': 'h264', 'width': 1920, 'height': 1080},
        'audio': {
          'codec_name': 'aac',
          'tags': {'language': 'eng'},
        },
        'collection_titles': [
          {'title': 'Installment Two', 'year': 2024},
        ],
      },
    });
    expect(info.ratings, hasLength(3));
    expect(info.ratings.singleWhere((r) => r.kind == 'critic').scale, 100);
    expect(info.technical['Resolution'], '1920 × 1080');
    expect(info.technical['Audio language'], 'eng');
    expect(info.collectionTitles.single['year'], 2024);
    final restored = ItemInfo.fromJson(info.toJson());
    expect(
      restored.ratings.map((r) => r.toJson()),
      info.ratings.map((r) => r.toJson()),
    );
    expect(restored.technical, info.technical);
    expect(
      ItemInfo.fromResponse({
        'info': {'name': 'A movie 4K'},
      }).technical,
      isEmpty,
    );
    expect(
      ContentRating.fromJson({'provider': 'IMDb', 'value': 11, 'scale': 10}),
      isNull,
    );
    expect(
      ContentRating.fromJson({
        'provider': 'IMDb',
        'value': 8,
        'scale': 10,
        'kind': 42,
      }),
      isNull,
    );
  });
  test('artwork archives reject path traversal and malformed data before file operations', () async {
    await expectLater(
      EvolutionArtArchive.validate({'../private.png': 'AA=='}),
      throwsFormatException,
    );
  });
  late AppDatabase db;
  late EntertainmentStore store;
  late Item a, b, c;
  late int account, other;
  setUp(() {
    db = AppDatabase.memory();
    store = EntertainmentStore(db.raw);
    account = Account(
      name: 'Synthetic A',
      kind: AccountKind.m3u,
      url: 'https://example.invalid/a',
    ).insert(db.raw).id!;
    other = Account(
      name: 'Synthetic B',
      kind: AccountKind.m3u,
      url: 'https://example.invalid/b',
    ).insert(db.raw).id!;
    a = Item(
      accountId: account,
      type: ItemType.movie,
      name: 'A winter story HD',
      streamId: 'a',
      rating: '8.0',
    ).insert(db.raw);
    b = Item(
      accountId: account,
      type: ItemType.movie,
      name: 'Other story',
      streamId: 'b',
      rating: '5.0',
    ).insert(db.raw);
    c = Item(
      accountId: other,
      type: ItemType.movie,
      name: 'A winter story 4K',
      streamId: 'c',
      rating: '7.5',
    ).insert(db.raw);
    for (final item in [a, c]) {
      ItemInfoStore.save(
        db.raw,
        accountId: item.accountId,
        type: item.type,
        streamId: item.streamId,
        info: ItemInfo()
          ..genre = 'Drama'
          ..year = 2020
          ..rating = 8
          ..plot = 'A winter holiday story',
      );
    }
  });
  tearDown(() => db.close());
  test('independent rating selection and fallback preserve critic and audience labels and filter scores', () {
    final info = ItemInfo()
      ..ratings = [
        const ContentRating('IMDb', 8.1, 10),
        const ContentRating('Rotten Tomatoes', 92, 100, kind: 'critic'),
        const ContentRating('Rotten Tomatoes', 85, 100, kind: 'audience'),
      ];
    store.setting('ratingProvider', 'Rotten Tomatoes');
    expect(store.ratings(a, info).first.kind, 'critic');
    expect(store.rating(a, info), closeTo(9.2, .0001));
    expect(
      store.ratings(a, info).where((r) => r.provider == 'Rotten Tomatoes'),
      hasLength(2),
    );
    store.setting('multipleRatings', false);
    expect(store.ratings(a, info), hasLength(1));
    store.setting('ratingProvider', 'Metacritic');
    store.setting('fallback', false);
    expect(store.ratings(a, info), isEmpty);
  });
  OrganizedLibrary library() => OrganizedLibrary.read(db.raw);
  test('new migration preserves accounts and provider rows while storing separate overrides', () {
    store.overrideInfo(a, {'title': 'My local title', 'year': 2021});
    expect(store.effectiveItem(a).name, 'My local title');
    expect(Item.all(db.raw).first.name, 'A winter story HD');
    expect(Account.all(db.raw).length, 2);
    expect(
      db.raw.select(
        "SELECT identifier FROM grdb_migrations WHERE identifier='v9-entertainment-evolution'",
      ),
      hasLength(1),
    );
  });
  test('smart collections require actual metadata and update after library changes', () {
    final id = store.createGroup(
      account,
      'Drama since 2019',
      rule: SmartRule(genres: 'Drama', minYear: 2019, minRating: 7).toJson(),
    );
    expect(
      store
          .members(library().collections.single, library())
          .map((t) => t.item.streamId),
      ['a'],
    );
    ItemInfoStore.save(
      db.raw,
      accountId: b.accountId,
      type: b.type,
      streamId: b.streamId,
      info: ItemInfo()
        ..genre = 'Drama'
        ..year = 2022
        ..rating = 9,
    );
    expect(
      store.members(library().collections.single, library()),
      hasLength(2),
    );
    expect(store.get('group', id)['rule'], isNotNull);
  });
  test('named watchlists preserve the original watchlist and prevent cross-playlist membership', () {
    LibraryOrganizer.toggleWatchlist(db.raw, a);
    final one = store.createGroup(account, 'Weekend', watchlist: true),
        two = store.createGroup(account, 'Later', watchlist: true);
    LibraryOrganizer.addToCollection(db.raw, one, a);
    LibraryOrganizer.addToCollection(db.raw, two, b);
    expect(LibraryOrganizer.isWatchlisted(db.raw, a), isTrue);
    expect(store.sortedGroups(library(), watchlists: true), hasLength(2));
    expect(
      () => LibraryOrganizer.addToCollection(db.raw, one, c),
      throwsArgumentError,
    );
    LibraryOrganizer.deleteCollection(db.raw, two);
    expect(LibraryOrganizer.isWatchlisted(db.raw, a), isTrue);
    expect(
      store
          .members(library().collections.single, library())
          .single
          .item
          .streamId,
      'a',
    );
  });
  test('seasonal defaults are created once and respect date windows and disable controls', () {
    store.ensureSeasonal(account);
    store.ensureSeasonal(account);
    expect(library().collections, hasLength(7));
    final winter = library().collections.singleWhere((g) => g.name == 'Winter');
    expect(
      store.members(winter, library(), date: DateTime(2026, 12, 10)),
      hasLength(1),
    );
    expect(
      store.members(winter, library(), date: DateTime(2026, 7, 10)),
      isEmpty,
    );
    store.setting('seasonal', false);
    expect(
      store.members(winter, library(), date: DateTime(2026, 12, 10)),
      isEmpty,
    );
  });
  test('nested collections reject cycles and cross-account parents', () {
    final parent = store.createGroup(account, 'Parent'),
        child = store.createGroup(account, 'Child'),
        foreign = store.createGroup(other, 'Foreign');
    store.configureGroup(child, {'parent': parent});
    expect(
      () => store.configureGroup(parent, {'parent': child}),
      throwsFormatException,
    );
    expect(
      () => store.configureGroup(child, {'parent': foreign}),
      throwsFormatException,
    );
  });
  test('hidden titles and local names affect empty-filter browsing without altering provider records', () {
    store.flag(a, 'hidden', true);
    store.overrideInfo(b, {'title': 'My film'});
    final visible = CategoryFilter('').visible(Item.all(db.raw), db.raw);
    expect(visible.any((i) => i.id == a.id), isFalse);
    expect(visible.firstWhere((i) => i.id == b.id).name, 'My film');
    expect(
      Item.all(db.raw).firstWhere((i) => i.id == b.id).name,
      'Other story',
    );
    store.flag(a, 'hidden', false);
    expect(CategoryFilter('').visible(Item.all(db.raw), db.raw), hasLength(3));
  });
  test('metadata overrides reject executable URLs, credentials, unsupported fields and invalid years', () {
    for (final fields in [
      {'posterURL': 'file:///C:/private.png'},
      {'posterURL': 'https://user:secret@example.invalid/image'},
      {'year': 1500},
      {'script': 'run'},
    ]) {
      expect(() => store.overrideInfo(a, fields), throwsFormatException);
    }
    store.overrideInfo(a, {
      'title': 'Personal title',
      'year': 2022,
      'genre': 'Comedy',
    });
    expect(
      store.effectiveInfo(a, ItemInfo()..plot = 'Provider plot').plot,
      'Provider plot',
    );
    expect(store.effectiveInfo(a, null).year, 2022);
    store.remove('metadata', libraryKey(a));
    expect(store.title(a), a.name);
  });
  test('exclusions, preferred genres and content priorities are local and playlist scoped', () {
    final titles = library().titles;
    store.flag(b, 'priority', 'High Priority');
    expect(store.personalized(titles).first.item.id, b.id);
    store.flag(a, 'excluded', true);
    store.setting('excludedGenres', 'drama');
    expect(store.personalized(titles).map((t) => t.item.id), [b.id]);
    expect(store.get('title', libraryKey(c))['excluded'], isNull);
  });
  test('duplicates require known matching year and media type', () {
    expect(
      store.duplicateVersions(library().titles).values.single,
      hasLength(2),
    );
    db.raw.execute('DELETE FROM item_info WHERE accountId=?', [other]);
    expect(store.duplicateVersions(library().titles), isEmpty);
  });
  test('opt-in catalog grouping preserves original rows and unknown years', () {
    expect(store.consolidateVersions([a, b, c]), [a, b, c]);
    store.setting('groupVersions', true);
    expect(store.consolidateVersions([a, b, c]), [a, b]);
    expect(Item.all(db.raw).length, 3);
    db.raw.execute('DELETE FROM item_info WHERE accountId=?', [other]);
    expect(store.consolidateVersions([a, b, c]), [a, b, c]);
  });
  test('collection sharing excludes connections and imports only unique local matches atomically', () {
    final id = store.createGroup(account, 'Shared');
    LibraryOrganizer.addToCollection(db.raw, id, a);
    final exported = store.exportCollection(
      library().collections.single,
      library(),
    );
    expect(exported, isNot(contains('example.invalid')));
    expect(exported, isNot(contains('accountId')));
    final imported = store.importCollection(exported, other, library());
    expect(imported, isNot(id));
    expect(
      library().collections.singleWhere((g) => g.id == imported).available,
      isEmpty,
    ); // no guessed HD/4K match
    final before = library().collections.length;
    final invalid = jsonDecode(exported) as Map;
    invalid['script'] = 'x';
    expect(
      () => db.write(
        (d) => store.importCollection(jsonEncode(invalid), account, library()),
      ),
      throwsFormatException,
    );
    expect(library().collections.length, before);
  });
  test('portable collections retain inactive seasonal rules, ordered children and watchlists', () {
    final root = store.createGroup(account, 'Seasonal parent');
    final child = store.createGroup(
      account,
      'Nested watchlist',
      watchlist: true,
    );
    LibraryOrganizer.addToCollection(db.raw, root, a);
    LibraryOrganizer.addToCollection(db.raw, child, b);
    store.configureGroup(root, {
      'seasonal': true,
      'enabled': false,
      'start': '12-01',
      'end': '01-15',
      'position': 4,
    });
    store.configureGroup(child, {
      'parent': root,
      'watchlist': true,
      'position': 2,
      'rule': SmartRule(genres: 'Drama').toJson(),
    });
    final exported = store.exportCollection(
      library().collections.singleWhere((g) => g.id == root),
      library(),
    );
    final payload = jsonDecode(exported) as Map;
    expect(payload['version'], 2);
    expect(payload['titles'], hasLength(1));
    expect(exported, isNot(contains(root)));
    final restored = store.importCollection(exported, account, library());
    expect(store.get('group', restored), {
      'seasonal': true,
      'enabled': false,
      'start': '12-01',
      'end': '01-15',
      'position': 4,
    });
    final children = library().collections
        .where((g) => store.get('group', g.id)['parent'] == restored)
        .toList();
    expect(children, hasLength(1));
    expect(store.get('group', children.single.id)['watchlist'], isTrue);
    expect(store.get('group', children.single.id)['rule'], isNotNull);
    expect(children.single.available.single.item.id, b.id);
    expect(
      library().collections
          .singleWhere((g) => g.id == restored)
          .available
          .single
          .item
          .id,
      a.id,
    );
  });
  test(
    'legacy sharing imports and malformed nested input leaves no partial data',
    () {
      final legacy = jsonEncode({
        'format': 'tv-collection',
        'version': 1,
        'name': 'Legacy',
        'titles': [
          {'title': a.name, 'type': 'movie'},
        ],
      });
      final id = store.importCollection(legacy, account, library());
      expect(
        library().collections.singleWhere((g) => g.id == id).available,
        hasLength(1),
      );
      final payload = jsonDecode(
        store.exportCollection(
          library().collections.singleWhere((g) => g.id == id),
          library(),
        ),
      ) as Map;
      final before = library().collections.length;
      payload['children'] = [
        {
          'name': 'Invalid',
          'config': {'parent': 'foreign'},
          'titles': [],
          'children': [],
        },
      ];
      expect(
        () => store.importCollection(jsonEncode(payload), account, library()),
        throwsFormatException,
      );
      expect(library().collections.length, before);
      payload['children'] = [
        {'name': 'Rejected child', 'config': {}, 'titles': [], 'children': []},
      ];
      db.raw.execute(
        "CREATE TRIGGER reject_collection BEFORE INSERT ON library_collection WHEN NEW.name='Rejected child' BEGIN SELECT RAISE(ABORT,'synthetic failure'); END",
      );
      expect(
        () => store.importCollection(jsonEncode(payload), account, library()),
        throwsException,
      );
      expect(library().collections.length, before);
    },
  );
  test(
    'recorded viewing totals use exact playlist identifiers and combined scope',
    () {
      store.addViewing(a, 60, DateTime(2026, 12, 1));
      store.addViewing(c, 120, DateTime(2026, 12, 1));
      expect(store.activity(accountId: account).single['seconds'], 60);
      expect(store.activity(accountId: other).single['seconds'], 120);
      expect(store.activity(), hasLength(2));
    },
  );
  test('requested-title notifications are disabled until opted in and require exact local matches', () {
    store.requestTitle(a.name);
    expect(store.availableRequests(library()), isEmpty);
    store.setting('notifications', true);
    expect(store.availableRequests(library()), [a.name.toLowerCase()]);
    store.requestTitle('Unavailable title');
    expect(store.availableRequests(library()), hasLength(1));
  });
  test('provider unavailability and rating fallback never invent a score', () {
    store.setting('ratingProvider', 'TMDb');
    store.setting('fallback', false);
    expect(store.rating(a, null), isNull);
    expect(EntertainmentStore.providerStatus('TMDb'), contains('Unavailable'));
    store.setting('fallback', true);
    expect(store.rating(a, null), 8);
    store.setting('movieRatings', false);
    expect(store.rating(a, null), isNull);
  });
  test('badge and section preferences reject invalid values and survive repository recreation', () {
    expect(() => store.setting('badgeSize', 100), throwsFormatException);
    expect(() => store.setting('badgeText', -1), throwsFormatException);
    expect(
      () => store.setting('detailOrder', 'plot,plot'),
      throwsFormatException,
    );
    store.setting('detailOrder', 'cast,plot,country,director');
    store.setting('posterRatings', false);
    expect(EntertainmentStore(db.raw).settings['posterRatings'], isFalse);
    expect(
      EntertainmentStore(db.raw).settings['detailOrder'],
      'cast,plot,country,director',
    );
  });
  test(
    'local viewing intervals ignore invalid samples and retain per-day totals',
    () {
      store.addViewing(a, 20, DateTime(2026, 12, 1));
      store.addViewing(a, 15, DateTime(2026, 12, 1));
      store.addViewing(a, double.nan, DateTime(2026, 12, 1));
      store.addViewing(a, 500, DateTime(2026, 12, 1));
      expect(store.all('activity').values.single['seconds'], 35);
      store.setting('statistics', false);
      store.addViewing(a, 10, DateTime(2026, 12, 1));
      expect(store.all('activity').values.single['seconds'], 35);
    },
  );
  test('archive validation rejects unsafe artwork, bad settings and cyclic collection graphs before restore', () {
    expect(
      () => EntertainmentStore.validateState([
        {
          'kind': 'metadata',
          'id': libraryKey(a),
          'data': {'posterURL': 'file:///private'},
        },
      ]),
      throwsFormatException,
    );
    expect(
      () => EntertainmentStore.validateState([
        {
          'kind': 'settings',
          'id': 'global',
          'data': {'badgeOpacity': 3},
        },
      ]),
      throwsFormatException,
    );
    expect(
      () => EntertainmentStore.validateState([
        {
          'kind': 'group',
          'id': 'a',
          'owner': 1,
          'data': {'parent': 'b'},
        },
        {
          'kind': 'group',
          'id': 'b',
          'owner': 1,
          'data': {'parent': 'a'},
        },
      ]),
      throwsFormatException,
    );
  });
  test('encrypted-backup payload remaps new state to restored playlist IDs and preserves existing accounts', () async {
    final source = await Harness.createPlain(withAccount: true, sync: true),
        target = await Harness.createPlain();
    try {
      final item = source.organizedForTest;
      final state = EntertainmentStore(source.model.db.raw);
      state.flag(item, 'hidden', true);
      state.overrideInfo(item, {'title': 'Local backup title'});
      final payload = await RecoveryBackup.capture(
        source.model,
        appearance: false,
        accounts: true,
        favorites: true,
        history: true,
        collections: true,
        passwords: false,
      );
      Account(
        name: 'Keep me',
        kind: AccountKind.m3u,
        url: 'https://example.invalid/keep',
      ).insert(target.model.db.raw);
      await RecoveryBackup.restore(
        target.model,
        payload,
        appearance: false,
        accounts: true,
        favorites: true,
        history: true,
        collections: true,
        passwords: false,
      );
      final restored = target.model.accounts.firstWhere(
        (a) => a.kind == AccountKind.xtream,
      );
      expect(restored.id, isNot(source.model.account!.id));
      expect(
        EntertainmentStore(target.model.db.raw).get(
          'title',
          '${restored.id}:${item.type.name}:${item.streamId}',
        )['hidden'],
        isTrue,
      );
      expect(target.model.accounts.any((a) => a.name == 'Keep me'), isTrue);
      final appearanceOnly = await RecoveryBackup.capture(
        source.model,
        appearance: true,
        accounts: false,
        favorites: false,
        history: false,
        collections: false,
        passwords: false,
      );
      await RecoveryBackup.restore(
        target.model,
        appearanceOnly,
        appearance: true,
        accounts: false,
        favorites: false,
        history: false,
        collections: false,
        passwords: false,
      );
    } finally {
      source.model.dispose();
      target.model.dispose();
      source.db.close();
      target.db.close();
    }
  });
}

extension on Harness {
  Item get organizedForTest => model.organizedLibrary.titles.first.item;
}
