import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/core/discovery.dart';
import 'package:iptvmac/core/item_info.dart';
import 'package:iptvmac/core/library_organizer.dart';
import 'package:iptvmac/core/models.dart';

LibraryTitle title(
  String id, {
  int account = 1,
  ItemType type = ItemType.movie,
  String? genre,
  int? year,
  double? rating,
  int? minutes,
  bool watchlist = false,
  String? category = 'a',
  String? cast,
  String? director,
  String? country,
}) => LibraryTitle(
  Item(
    accountId: account,
    type: type,
    name: 'Title $id',
    streamId: id,
    categoryId: category,
  ),
  watchlisted: watchlist,
  info: ItemInfo()
    ..genre = genre
    ..year = year
    ..rating = rating
    ..durationMinutes = minutes
    ..cast = cast
    ..director = director
    ..country = country,
);

void main() {
  test('all active filters intersect; unknown metadata never passes numeric filters', () {
    final good = title(
      'good',
      genre: 'Drama, Action',
      year: 2022,
      rating: 8,
      minutes: 90,
      watchlist: true,
    );
    final rows = [
      good,
      title('unknown'),
      title(
        'old',
        genre: 'Drama',
        year: 1990,
        rating: 9,
        minutes: 90,
        watchlist: true,
      ),
    ];
    final f = DiscoveryFilter(
      type: ItemType.movie,
      genre: 'drama',
      minYear: 2020,
      maxYear: 2029,
      minRating: 7,
      maxMinutes: 100,
      watchlistOnly: true,
      favoritesOnly: true,
      watched: 'Unwatched',
    );
    expect(discover(rows, f, favorites: {good.key}).map((m) => m.title.key), [
      good.key,
    ]);
    expect(discover(rows, f), isEmpty);
  });
  test('category identity includes playlist and media type', () {
    final movie = title('m'),
        series = title('s', type: ItemType.series),
        other = title('x', account: 2);
    expect(
      discover([
        movie,
        series,
        other,
      ], DiscoveryFilter(category: discoveryCategory(movie.item))).single.title,
      movie,
    );
  });
  test('watch states respect manual completion and real progress', () {
    final fresh = title('new'),
        partial = title('partial')
          ..lastWatched = DateTime(2026)
          ..fraction = .4,
        manual = title('manual')..manuallyWatched = true;
    final rows = [fresh, partial, manual];
    expect(
      discover(rows, const DiscoveryFilter(watched: 'Unwatched')).single.title,
      fresh,
    );
    expect(
      discover(
        rows,
        const DiscoveryFilter(watched: 'In progress'),
      ).single.title,
      partial,
    );
    expect(
      discover(rows, const DiscoveryFilter(watched: 'Completed')).single.title,
      manual,
    );
  });
  test('search uses title actor director words without querying providers', () {
    final t = title('one');
    t.info!
      ..cast = 'Jane Doe'
      ..director = 'Alex Person';
    expect(discover([t], const DiscoveryFilter(text: 'Jane Alex')).length, 1);
    expect(discover([t], const DiscoveryFilter(text: 'Jane missing')), isEmpty);
  });
  test(
    'recommendations explain exact genres; category fallback ranks lower',
    () {
      final seed = title('seed', genre: 'Action, Drama')
            ..lastWatched = DateTime(2026),
          same = title('same', genre: 'Drama'),
          fallback = title('fallback'),
          other = title('other', account: 2, genre: 'Drama'),
          watched = title('watched', genre: 'Drama')..manuallyWatched = true;
      final result = discover(
        [
          seed,
          fallback,
          same,
          watched,
          other,
          title('series', type: ItemType.series, genre: 'Drama'),
        ],
        const DiscoveryFilter(),
        because: seed,
      );
      expect(result.map((m) => m.title), [same, other, fallback]);
      expect(result.first.reason, contains('genres: drama'));
      expect(result.last.reason, contains('same provider category'));
    },
  );
  test('recommendations do not infer similar genre from substrings or absent categories', () {
    final seed = title('seed', genre: 'War', category: null);
    expect(
      discover(
        [title('x', genre: 'Award', category: null)],
        const DiscoveryFilter(),
        because: seed,
      ),
      isEmpty,
    );
  });
  test('sorting puts unknown ratings years last with stable ties', () {
    final a = title('a', year: 2020, rating: 8),
        b = title('b'),
        c = title('c', year: 2024, rating: 9);
    for (final sort in ['Rating', 'Newest year']) {
      expect(
        discover([b, a, c], DiscoveryFilter(sort: sort)).map((m) => m.title),
        [c, a, b],
      );
    }
  });
  test(
    'Surprise Me obeys filtered eligibility and avoids immediate repeats',
    () {
      final a = title('a', watchlist: true), b = title('b', watchlist: true);
      final pool = discover([
        a,
        b,
        title('no'),
        title('live', type: ItemType.live),
      ], const DiscoveryFilter(watchlistOnly: true));
      expect(surpriseMe(pool, previousKey: a.key, random: Random(1))!.title, b);
      expect(surpriseMe([pool.first], previousKey: a.key)!.title, a);
      expect(surpriseMe([]), isNull);
    },
  );
  test('visible snapshot is authoritative; absent titles cannot be recommended or picked', () {
    final visible = title('safe', genre: 'Drama');
    final seed = title('seed', genre: 'Drama');
    expect(
      discover([visible], const DiscoveryFilter(), because: seed).single.title,
      visible,
    );
  });
  test(
    'recommendations use cast, director and country signals across playlists',
    () {
      final seed = title(
        'seed',
        genre: 'Drama',
        cast: 'Jane Doe, John Smith',
        director: 'Alex Person',
        country: 'USA',
      );
      final castMatch = title('cast', cast: 'Jane Doe', country: 'Canada');
      final directorMatch = title('director', director: 'Alex Person');
      final countryMatch = title('country', country: 'USA');
      final otherPlaylist = title('other', account: 2, genre: 'Drama');
      final results = discover(
        [seed, castMatch, directorMatch, countryMatch, otherPlaylist],
        const DiscoveryFilter(),
        because: seed,
      );
      expect(results.map((m) => m.title), [
        otherPlaylist,
        directorMatch,
        castMatch,
        countryMatch,
      ]);
      expect(results.first.reason, contains('genres: drama'));
      expect(results[1].reason, contains('director: Alex Person'));
      expect(results[2].reason, contains('cast: jane doe'));
    },
  );
  test('country and runtime range filters require known metadata', () {
    final valid = title('valid', minutes: 95, country: 'United States, Canada');
    final tooShort = title('short', minutes: 20, country: 'United States');
    final unknown = title('unknown');
    final result = discover(
      [valid, tooShort, unknown],
      const DiscoveryFilter(country: 'canada', minMinutes: 90, maxMinutes: 120),
    );
    expect(result.map((m) => m.title), [valid]);
  });
  test('duplicate detection is conservative and can collapse cross-playlist copies', () {
    final first = title('same', account: 1, year: 2020);
    final second = title('same', account: 2, year: 2020);
    final differentYear = title('same', account: 3, year: 2021);
    final visible = discover([
      first,
      second,
      differentYear,
    ], const DiscoveryFilter());
    expect(visible.length, 3);
    expect(visible.first.availableCopies, 2);
    final collapsed = discover([
      first,
      second,
      differentYear,
    ], const DiscoveryFilter(hideDuplicates: true));
    expect(collapsed.length, 2);
    final unknownYearA = title('unknown-year', account: 1);
    final unknownYearB = title('unknown-year', account: 2);
    final unknownYearCopies = discover([
      unknownYearA,
      unknownYearB,
    ], const DiscoveryFilter());
    expect(unknownYearCopies.map((m) => m.availableCopies), [1, 1]);
  });
  test('saved filter JSON round-trips supported fields', () {
    const original = DiscoveryFilter(
      text: 'Jane Doe',
      type: ItemType.movie,
      country: 'usa',
      minMinutes: 60,
      maxMinutes: 120,
      hideDuplicates: true,
      sort: 'Runtime shortest',
    );
    final restored = DiscoveryFilter.fromJson(original.toJson());
    expect(restored.text, original.text);
    expect(restored.type, original.type);
    expect(restored.country, original.country);
    expect(restored.minMinutes, original.minMinutes);
    expect(restored.maxMinutes, original.maxMinutes);
    expect(restored.hideDuplicates, isTrue);
    expect(restored.sort, original.sort);
  });
  test('ten thousand titles support combined local filters', () {
    final rows = [
      for (var i = 0; i < 10000; i++)
        title(
          '$i',
          genre: i.isEven ? 'Drama' : 'Comedy',
          year: 2020,
          rating: 8,
        ),
    ];
    final result = discover(
      rows,
      const DiscoveryFilter(genre: 'drama', minYear: 2020, minRating: 7),
    );
    expect(result.length, 5000);
    expect(surpriseMe(result, random: Random(3)), isNotNull);
  });
  test(
    'country filter matches normalized metadata and ignores missing countries',
    () {
      final usa = title('usa', country: 'United States');
      final canada = title('canada', country: 'Canada');
      final unknown = title('unknown');
      expect(
        discover(
          [usa, canada, unknown],
          const DiscoveryFilter(country: 'united states'),
        ).map((match) => match.title),
        [usa],
      );
    },
  );
}
