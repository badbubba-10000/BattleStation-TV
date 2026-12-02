import 'package:iptvmac/core/entertainment_evolution.dart';
import 'package:iptvmac/app/watch_progress.dart';
import 'package:iptvmac/core/library_organizer.dart';
import 'package:iptvmac/core/discovery.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/core/user_data.dart';

import 'dashboard_model.dart';

const dashboardSourceLabels = {
  'collection': 'Custom / smart collection',
  'featuredMovies': 'Featured movies',
  'featuredSeries': 'Featured series',
  'recentMovies': 'Recent movies (import order)',
  'recentSeries': 'Recent series (import order)',
  'continue': 'Continue watching',
  'recommended': 'Local genre recommendations',
  'because': 'Because you watched (local metadata)',
  'watchlist': 'Watchlist',
  'history': 'Watch History',
  'rating': 'Provider top-rated (not popularity)',
  'favoriteMovies': 'Favorite movies',
  'favoriteSeries': 'Favorite series',
};

/// Bounded, local catalogue queries. No downloads or fabricated popularity data.
List<Item>? dashboardSourceItems(
  LibraryModel model,
  DashboardInstance instance,
  int? accountId,
) {
  if (!dashboardSourceLabels.containsKey(instance.sort)) return null;
  if (instance.sort == 'recommended' &&
      EntertainmentStore.words(
        EntertainmentStore(model.db.raw).settings['preferredGenres'] as String,
      ).isNotEmpty) {
    final library = accountId == null
        ? model.allOrganizedLibrary
        : model.organizedLibrary;
    return EntertainmentStore(model.db.raw)
        .personalized(library.titles)
        .where((t) => accountId == null || t.item.accountId == accountId)
        .take(instance.maxItems)
        .map((t) => t.item)
        .toList();
  }
  if (instance.sort == 'collection') {
    final library = accountId == null
        ? model.allOrganizedLibrary
        : model.organizedLibrary;
    final collection = library.collections
        .where((c) => c.id == instance.categoryId)
        .firstOrNull;
    if (collection == null) return [];
    final store = EntertainmentStore(model.db.raw);
    return store
        .members(collection, library)
        .where((t) => !store.hidden(t.item))
        .take(instance.maxItems)
        .map((t) => t.item)
        .toList();
  }
  bool included(Item item) =>
      (accountId == null || item.accountId == accountId) &&
      (instance.categoryId == null || item.categoryId == instance.categoryId);
  if (instance.sort == 'watchlist' || instance.sort == 'because') {
    final library = accountId == null
        ? model.allOrganizedLibrary
        : model.organizedLibrary;
    if (instance.sort == 'watchlist') {
      return library.titles
          .where((t) => t.watchlisted && included(t.item))
          .take(instance.maxItems)
          .map((t) => t.item)
          .toList();
    }
    final history =
        library.titles.where((t) => t.started && included(t.item)).toList()
          ..sort((a, b) => b.lastWatched!.compareTo(a.lastWatched!));
    if (history.isEmpty) return [];
    return discover(
      EntertainmentStore(model.db.raw)
          .personalized(library.titles.where((t) => included(t.item))),
      const DiscoveryFilter(),
      because: history.first,
    ).take(instance.maxItems).map((match) => match.title.item).toList();
  }
  if (instance.sort == 'history') {
    final history =
        (accountId == null ? model.allOrganizedLibrary : model.organizedLibrary)
            .titles
            .where((t) => t.started && included(t.item))
            .toList()
          ..sort((a, b) => b.lastWatched!.compareTo(a.lastWatched!));
    return history.take(instance.maxItems).map((t) => t.item).toList();
  }
  if (instance.sort == 'continue') {
    if (accountId == null && !model.allPlaylists) {
      final excluded = LibraryOrganizer.watchedKeys(model.db.raw);
      return [
        for (final type in [ItemType.movie, ItemType.series])
          ...WatchProgress.continueEntries(
            model.db.raw,
            type: type,
            limit: instance.maxItems,
            excluded: excluded,
          ),
      ].map((e) => e.item).where(included).take(instance.maxItems).toList();
    }
    return [
      ...model.continueMovies,
      ...model.continueSeries,
    ].map((e) => e.item).where(included).take(instance.maxItems).toList();
  }
  final type =
      instance.sort.endsWith('Series') ||
          (instance.kind == DashboardKind.series &&
              !instance.sort.endsWith('Movies'))
      ? ItemType.series
      : ItemType.movie;
  if (instance.sort.startsWith('favorite')) {
    return UserData.favorites(
      model.db.raw,
      type: type,
      accountId: accountId,
    ).where(included).take(instance.maxItems).toList();
  }
  var category = instance.categoryId;
  if (instance.sort == 'recommended' && category == null) {
    category = [...model.continueMovies, ...model.continueSeries]
        .map((e) => e.item)
        .where(
          (item) =>
              item.type == type &&
              (accountId == null || item.accountId == accountId) &&
              item.categoryId != null,
        )
        .firstOrNull
        ?.categoryId;
  }
  final rated = instance.sort == 'rating';
  final order = instance.sort.startsWith('recent')
      ? 'id DESC'
      : rated
      ? 'CAST(rating AS REAL) DESC, id'
      : 'id';
  return model.categoryFilter.visible([
    for (final row in model.db.raw.select(
      'SELECT * FROM item WHERE type=? AND (? IS NULL OR accountId=?) AND (? IS NULL OR categoryId=?) ${rated ? 'AND CAST(rating AS REAL)>0' : ''} ORDER BY $order LIMIT ?',
      [type.name, accountId, accountId, category, category, instance.maxItems],
    ))
      Item.fromRow(row),
  ], model.db.raw);
}
