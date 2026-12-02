import 'dart:math';

import 'library_organizer.dart';
import 'models.dart';
import 'natural_sort.dart';

String discoveryCategory(Item i) =>
    '${i.accountId}:${i.type.name}:${i.categoryId}';

Set<String> discoveryGenres(LibraryTitle t) => (t.info?.genre ?? '')
    .split(RegExp(r'[,;/|]'))
    .map((s) => s.trim().toLowerCase())
    .where((s) => s.isNotEmpty)
    .toSet();

Set<String> discoveryPeople(LibraryTitle t) => (t.info?.cast ?? '')
    .split(RegExp(r'[,;|]'))
    .map((s) => s.trim().toLowerCase())
    .where((s) => s.length >= 2)
    .toSet();

Set<String> discoveryCountries(LibraryTitle t) => (t.info?.country ?? '')
    .split(RegExp(r'[,;/|]'))
    .map((s) => s.trim().toLowerCase())
    .where((s) => s.isNotEmpty)
    .toSet();

String discoveryDuplicateKey(LibraryTitle title) {
  final name = (title.info?.title ?? title.item.name)
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
  // Without a known year, two same-named entries may be remakes or editions.
  // Do not collapse them across accounts unless metadata can disambiguate them.
  if (title.year == null) {
    return '${title.item.accountId}|${title.item.type.name}|$name|${title.item.streamId}';
  }
  return '${title.item.type.name}|$name|${title.year}';
}

class DiscoveryFilter {
  const DiscoveryFilter({
    this.text = '',
    this.type,
    this.genre,
    this.category,
    this.country,
    this.minYear,
    this.maxYear,
    this.minRating,
    this.minMinutes,
    this.maxMinutes,
    this.watched = 'Any',
    this.watchlistOnly = false,
    this.favoritesOnly = false,
    this.hideDuplicates = false,
    this.sort = 'Name',
  });

  final String text, watched, sort;
  final ItemType? type;
  final String? genre, category, country;
  final int? minYear, maxYear, minMinutes, maxMinutes;
  final double? minRating;
  final bool watchlistOnly, favoritesOnly, hideDuplicates;

  Map<String, dynamic> toJson() => {
    'text': text,
    'type': type?.name,
    'genre': genre,
    'category': category,
    'country': country,
    'minYear': minYear,
    'maxYear': maxYear,
    'minRating': minRating,
    'minMinutes': minMinutes,
    'maxMinutes': maxMinutes,
    'watched': watched,
    'watchlistOnly': watchlistOnly,
    'favoritesOnly': favoritesOnly,
    'hideDuplicates': hideDuplicates,
    'sort': sort,
  };

  factory DiscoveryFilter.fromJson(Map<String, dynamic> json) {
    int? integer(String key) =>
        json[key] is num ? (json[key] as num).toInt() : null;
    final type = ItemType.parse(json['type']);
    final watched = json['watched'];
    final sort = json['sort'];
    return DiscoveryFilter(
      text: json['text'] is String
          ? (json['text'] as String).substring(
              0,
              (json['text'] as String).length > 160
                  ? 160
                  : (json['text'] as String).length,
            )
          : '',
      type: type == ItemType.live ? null : type,
      genre: json['genre'] is String ? json['genre'] as String : null,
      category: json['category'] is String ? json['category'] as String : null,
      country: json['country'] is String ? json['country'] as String : null,
      minYear: integer('minYear'),
      maxYear: integer('maxYear'),
      minRating: json['minRating'] is num
          ? (json['minRating'] as num).toDouble()
          : null,
      minMinutes: integer('minMinutes'),
      maxMinutes: integer('maxMinutes'),
      watched:
          const {
            'Any',
            'Unwatched',
            'In progress',
            'Completed',
          }.contains(watched)
          ? watched as String
          : 'Any',
      watchlistOnly: json['watchlistOnly'] == true,
      favoritesOnly: json['favoritesOnly'] == true,
      hideDuplicates: json['hideDuplicates'] == true,
      sort:
          const {
            'Name',
            'Rating',
            'Personal priority',
            'Newest year',
            'Oldest year',
            'Recently watched',
            'Runtime shortest',
            'Runtime longest',
          }.contains(sort)
          ? sort as String
          : 'Name',
    );
  }

  bool accepts(LibraryTitle t, Set<String> favorites) {
    if (t.item.type == ItemType.live || (type != null && type != t.item.type)) {
      return false;
    }
    if (category != null && discoveryCategory(t.item) != category) return false;
    if (genre != null && !discoveryGenres(t).contains(genre)) return false;
    final selectedCountry = country;
    if (selectedCountry != null &&
        !discoveryCountries(t).contains(selectedCountry.toLowerCase())) {
      return false;
    }
    if (minYear != null && (t.year == null || t.year! < minYear!)) return false;
    if (maxYear != null && (t.year == null || t.year! > maxYear!)) return false;
    if (minRating != null && (t.rating == null || t.rating! < minRating!)) {
      return false;
    }
    final minutes = t.info?.durationMinutes;
    if (minMinutes != null && (minutes == null || minutes < minMinutes!)) {
      return false;
    }
    if (maxMinutes != null &&
        (minutes == null || minutes <= 0 || minutes > maxMinutes!)) {
      return false;
    }
    if ((watchlistOnly && !t.watchlisted) ||
        (favoritesOnly && !favorites.contains(t.key)))
      return false;
    if (watched == 'Unwatched' && (t.started || t.completed)) return false;
    if (watched == 'In progress' && (!t.started || t.completed)) return false;
    if (watched == 'Completed' && !t.completed) return false;
    final terms = text
        .toLowerCase()
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty);
    final haystack =
        '${t.item.name} ${t.info?.title ?? ''} ${t.info?.cast ?? ''} '
                '${t.info?.director ?? ''} ${t.info?.country ?? ''}'
            .toLowerCase();
    return terms.every(haystack.contains);
  }
}

class DiscoveryMatch {
  const DiscoveryMatch(
    this.title, {
    this.reason,
    this.score = 0,
    this.availableCopies = 1,
  });
  final LibraryTitle title;
  final String? reason;
  final int score;
  final int availableCopies;
}

/// Operates only on the already imported, visible local snapshot. It never
/// triggers provider requests, paid metadata services or fabricated metadata.
List<DiscoveryMatch> discover(
  Iterable<LibraryTitle> visible,
  DiscoveryFilter filter, {
  Set<String> favorites = const {},
  LibraryTitle? because,
}) {
  final seedGenres = because == null ? <String>{} : discoveryGenres(because);
  final seedPeople = because == null ? <String>{} : discoveryPeople(because);
  final seedDirector = (because?.info?.director ?? '').trim().toLowerCase();
  final seedCountries = because == null
      ? <String>{}
      : discoveryCountries(because);
  final result = <DiscoveryMatch>[];

  for (final title in visible) {
    if (!filter.accepts(title, favorites)) continue;
    String? reason;
    var score = 0;
    if (because != null) {
      if (title.key == because.key ||
          title.started ||
          title.completed ||
          title.item.type != because.item.type)
        continue;

      final sharedGenres = discoveryGenres(
        title,
      ).intersection(seedGenres).toList()..sort();
      final sharedPeople = discoveryPeople(
        title,
      ).intersection(seedPeople).toList()..sort();
      final director = (title.info?.director ?? '').trim().toLowerCase();
      final sharedCountries = discoveryCountries(
        title,
      ).intersection(seedCountries).toList()..sort();
      final reasons = <String>[];
      if (sharedGenres.isNotEmpty) {
        score += sharedGenres.length * 20;
        reasons.add('genres: ${sharedGenres.join(', ')}');
      }
      if (sharedPeople.isNotEmpty) {
        score += sharedPeople.length * 8;
        reasons.add('cast: ${sharedPeople.take(3).join(', ')}');
      }
      if (seedDirector.isNotEmpty && director == seedDirector) {
        score += 15;
        reasons.add('director: ${title.info!.director}');
      }
      if (sharedCountries.isNotEmpty) {
        score += sharedCountries.length * 3;
        reasons.add('country: ${sharedCountries.join(', ')}');
      }
      // Provider category IDs are only comparable within the same account.
      if (title.item.accountId == because.item.accountId &&
          because.item.categoryId != null &&
          title.item.categoryId == because.item.categoryId) {
        score += 2;
        reasons.add('same provider category');
      }
      if (reasons.isEmpty) continue;
      reason =
          'Because you watched ${because.item.name}: ${reasons.join(' · ')}.';
    }
    result.add(DiscoveryMatch(title, reason: reason, score: score));
  }

  result.sort((a, b) {
    if (because != null && a.score != b.score)
      return b.score.compareTo(a.score);
    final x = a.title, y = b.title;
    int n = 0;
    switch (filter.sort) {
      case 'Rating':
        n = (y.rating ?? -1).compareTo(x.rating ?? -1);
        break;
      case 'Newest year':
        n = (y.year ?? -1).compareTo(x.year ?? -1);
        break;
      case 'Oldest year':
        n = (x.year ?? 9999).compareTo(y.year ?? 9999);
        break;
      case 'Recently watched':
        n = (y.lastWatched ?? DateTime(1970)).compareTo(
          x.lastWatched ?? DateTime(1970),
        );
        break;
      case 'Runtime shortest':
        n = (x.info?.durationMinutes ?? 99999).compareTo(
          y.info?.durationMinutes ?? 99999,
        );
        break;
      case 'Runtime longest':
        n = (y.info?.durationMinutes ?? -1).compareTo(
          x.info?.durationMinutes ?? -1,
        );
        break;
    }
    if (n != 0) return n;
    n = compareNames(x.item.name, y.item.name);
    return n != 0 ? n : x.key.compareTo(y.key);
  });

  final counts = <String, int>{};
  for (final match in result) {
    final key = discoveryDuplicateKey(match.title);
    counts[key] = (counts[key] ?? 0) + 1;
  }
  final withCounts = [
    for (final match in result)
      DiscoveryMatch(
        match.title,
        reason: match.reason,
        score: match.score,
        availableCopies: counts[discoveryDuplicateKey(match.title)] ?? 1,
      ),
  ];
  if (!filter.hideDuplicates) return withCounts;
  final seen = <String>{};
  return [
    for (final match in withCounts)
      if (seen.add(discoveryDuplicateKey(match.title))) match,
  ];
}

DiscoveryMatch? surpriseMe(
  List<DiscoveryMatch> matches, {
  String? previousKey,
  Random? random,
}) {
  final candidates = matches.where((m) => m.title.key != previousKey).toList();
  final pool = candidates.isEmpty ? matches : candidates;
  return pool.isEmpty ? null : pool[(random ?? Random()).nextInt(pool.length)];
}
