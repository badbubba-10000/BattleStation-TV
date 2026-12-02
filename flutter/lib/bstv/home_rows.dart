import 'dashboard_model.dart';

/// Uses the same instances, constraints, undo history and persistence as the
/// existing editor. Row order follows Y then X; gaps collapse in the live flow.
DashboardLayout factoryHomeRows(
  DashboardDevice device, [
  List<String> hidden = const [],
]) {
  final width = switch (device) {
    DashboardDevice.phone => 400.0,
    DashboardDevice.tablet => 800.0,
    DashboardDevice.desktop => 1200.0,
  };
  const rows = <(String, String, DashboardKind)>[
    ('featuredMovies', 'Featured', DashboardKind.featured),
    ('continue', 'Continue Watching', DashboardKind.movies),
    (
      'recentMovies',
      'Recently Added Movies · import order',
      DashboardKind.movies,
    ),
    (
      'recentSeries',
      'Recently Added Series · import order',
      DashboardKind.series,
    ),
    ('because', 'Because You Watched', DashboardKind.movies),
    ('watchlist', 'Watchlist', DashboardKind.movies),
    ('history', 'Watch History', DashboardKind.movies),
    ('favoriteMovies', 'Favorite Movies', DashboardKind.movies),
    ('favoriteSeries', 'Favorite Series', DashboardKind.series),
    ('rating', 'Provider Top Rated · not popularity', DashboardKind.movies),
    ('recommended', 'Local Genre Recommendations', DashboardKind.movies),
  ];
  return DashboardLayout(
    device: device,
    widgets: [
      for (final (i, row) in rows.indexed)
        DashboardInstance(
          id: i == 0 ? 'default-featured' : 'home-${row.$1}',
          kind: row.$3,
          title: i == 0 ? null : row.$2,
          sort: row.$1,
          x: 0,
          y: i * 380.0,
          width: width,
          height: 330,
          maxItems: i == 0 ? 3 : 24,
          displayStyle: 'carousel',
          visible: !hidden.contains(row.$3.name),
        ),
    ],
  );
}
