import 'adaptive_navigation.dart';
import 'package:iptvmac/bstv/background_scene.dart';
import 'package:iptvmac/ui/settings_edit_session.dart';

import 'dart:async';

import 'cinematic_hero.dart';
import 'home_sections.dart';
import 'library_workspace.dart';

import 'package:iptvmac/core/discovery.dart';

import 'mobile_hub_scaffold.dart';

// Original compact media layout, backed by the existing local catalogue.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/bstv/identity.dart';
import 'package:iptvmac/bstv/visual_design.dart';
import 'package:iptvmac/bstv/dashboard.dart';
import 'package:iptvmac/bstv/dashboard_model.dart';
import 'package:iptvmac/bstv/dashboard_sources.dart';
import 'package:iptvmac/ui/settings_screen.dart';
import 'package:iptvmac/bstv/interface_colors.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/ui/browse_screen.dart';
import 'package:iptvmac/ui/item_views.dart';
import 'package:iptvmac/ui/library_screen.dart';
import 'package:iptvmac/ui/downloads_screen.dart';
import 'package:iptvmac/ui/tv.dart';
import 'package:iptvmac/ui/tv_density.dart';
import 'package:iptvmac/ui/update_screen.dart';
import 'package:iptvmac/ui/demo_session.dart';
import 'package:iptvmac/ui/demo_pages.dart';
import 'package:iptvmac/ui/streaming_search.dart';
import 'package:iptvmac/ui/streaming_live.dart';

const _vodOnly = BstvIdentity.name == 'GET ETV';

class StreamingHubShell extends StatefulWidget {
  const StreamingHubShell({super.key, this.demo, this.onExitDemo});
  final DemoSession? demo;
  final VoidCallback? onExitDemo;
  @override
  State<StreamingHubShell> createState() => _StreamingHubShellState();
}

class _StreamingHubShellState extends State<StreamingHubShell> {
  String page = 'Home';
  String? librarySection;
  String? settingsCategory;
  final rail = FocusNode(canRequestFocus: false, skipTraversal: true);
  final content = FocusNode(canRequestFocus: false, skipTraversal: true);
  final last = <String, FocusNode>{};
  @override
  void dispose() {
    rail.dispose();
    content.dispose();
    super.dispose();
  }

  final settingsEdits = SettingsEditSession();
  void select(String value) async {
    if (page == 'Settings' &&
        value != 'Settings' &&
        settingsEdits.hasGuard &&
        !await settingsEdits.canLeave()) {
      return;
    }
    if (!mounted) return;
    final f = FocusManager.instance.primaryFocus;
    if (f != null && content.descendants.contains(f)) last[page] = f;
    final m = context.read<LibraryModel>();
    if (value == 'Movies') {
      m.setTab(ItemType.movie);
      if (m.searchText.isNotEmpty) m.setSearchText('');
      if (m.showCategoryIndex || m.selectedCategory != '__all') {
        m.selectCategory('__all');
      }
    }
    if (value == 'Series') {
      m.setTab(ItemType.series);
      if (m.searchText.isNotEmpty) m.setSearchText('');
      if (m.showCategoryIndex || m.selectedCategory != '__all') {
        m.selectCategory('__all');
      }
    }
    if (value == 'Live TV') m.setTab(ItemType.live);
    setState(() {
      settingsCategory = value.startsWith('Customize:')
          ? value.substring(10)
          : value == 'Customize'
          ? 'appearance'
          : null;
      librarySection = value.startsWith('Library:') ? value.substring(8) : null;
      page = value.startsWith('Library:')
          ? 'Library'
          : (value == 'Customize' || value.startsWith('Customize:'))
          ? 'Settings'
          : value;
    });
  }

  void contentFocus() {
    final f = last[page];
    if (f != null &&
        content.traversalDescendants.contains(f) &&
        f.context?.mounted == true) {
      f.requestFocus();
      return;
    }
    last.remove(page);
    content.traversalDescendants.firstOrNull?.requestFocus();
  }

  // Each navigation entry has exactly one actionable focus stop on TV.
  List<FocusNode> get railStops => rail.traversalDescendants
      .where(
        (n) =>
            n.context?.findAncestorWidgetOfExactType<HubNavigationButton>() !=
            null,
      )
      .toList();

  void selectedRailFocus() {
    final stops = railStops;
    final selected = stops
        .where(
          (n) =>
              n.context
                  ?.findAncestorWidgetOfExactType<HubNavigationButton>()
                  ?.label ==
              page,
        )
        .firstOrNull;
    (selected ?? stops.firstOrNull)?.requestFocus();
  }

  Widget body() => BackgroundCanvas(
    section: switch (page) {
      'Home' => 'home',
      'Movies' => 'movies',
      'Series' => 'series',
      'Library' || 'Favorites' => 'library',
      'Downloads' => 'downloads',
      'Settings' => 'settings',
      'DVR' => 'dvr',
      _ => null,
    },
    child: _content(),
  );
  Widget _content() {
    final demo = widget.demo;
    if (demo != null) {
      if (page == 'Downloads') return DemoDownloadsPage(session: demo);
      if (page == 'Live TV' || page == 'Guide' || page == 'DVR') {
        return StreamingLivePage(page: page, demo: demo);
      }
    }
    return switch (page) {
      'Home' => StreamingHome(onBrowse: select),
      'Movies' => const StreamingBrowse(
        key: ValueKey('hub-movies'),
        type: ItemType.movie,
      ),
      'Series' => const StreamingBrowse(
        key: ValueKey('hub-series'),
        type: ItemType.series,
      ),
      'Search' => StreamingSearch(demo: demo != null),
      'Library' => OrganizedLibraryScreen(
        key: ValueKey(librarySection),
        initialSection: librarySection,
      ),
      'Favorites' => const LibraryScreen(favoritesOnly: true),
      'Downloads' => const DownloadsScreen(),
      'Settings' => SettingsScreen(
        editSession: settingsEdits,
        key: ValueKey(settingsCategory),
        initialCategory: settingsCategory,
        demo: demo,
      ),
      _ => StreamingLivePage(page: page),
    };
  }

  @override
  Widget build(BuildContext context) {
    final m = context.watch<LibraryModel>();
    final custom =
        m.prefs.bstvTheme.layouts.isNotEmpty &&
        !m.prefs.bstvTheme.interface.homeRows;
    final items = <(String, IconData)>[
      ('Home', Icons.home_outlined),
      ('Movies', Icons.movie_outlined),
      ('Series', Icons.video_library_outlined),
      if (!_vodOnly) ...[
        ('Live TV', Icons.live_tv),
        ('Guide', Icons.view_timeline_outlined),
        ('DVR', Icons.fiber_manual_record_outlined),
      ],
      ('Library', Icons.bookmarks_outlined),
      ('Favorites', Icons.star_border),
      ('Downloads', Icons.download_outlined),
      ('Search', Icons.search),
      ('Settings', Icons.settings_outlined),
    ];
    Widget main = Focus(
      focusNode: content,
      child: LayoutBuilder(
        builder: (context, available) => Column(
          children: [
            if (widget.demo == null) const ReleaseUpdateBanner(),
            if (widget.demo != null)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: available.maxHeight * .4),
                child: SingleChildScrollView(
                  primary: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      children: [
                        const Text('DEMO MODE — Fictional, isolated library'),
                        TextButton(
                          onPressed: widget.onExitDemo,
                          child: const Text('Exit Demo'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: page == 'Home' && custom
                  ? BstvDashboard(
                      onNavigate: (i) => select(switch (i) {
                        1 => 'Live TV',
                        2 => 'Guide',
                        3 => 'Movies',
                        4 => 'Series',
                        6 => 'DVR',
                        5 => 'Downloads',
                        7 => 'Library',
                        8 => 'Customize',
                        9 => 'Settings',
                        _ => 'Home',
                      }),
                    )
                  : body(),
            ),
          ],
        ),
      ),
    );
    return PopScope(
      canPop: page == 'Home',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && page == 'Settings' && settingsEdits.panelCanPop) return;
        if (!didPop) {
          select('Home');
          if (isTelevision) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted &&
                  page == 'Home' &&
                  ModalRoute.of(context)?.isCurrent == true) {
                selectedRailFocus();
              }
            });
          }
        }
      },
      child: LayoutBuilder(
        builder: (context, size) {
          final profile = m.prefs.effectiveLayout(
            MediaQuery.sizeOf(context).shortestSide,
          );
          final narrow =
              !isTelevision &&
              (profile == DeviceLayoutProfile.phone || size.maxWidth < 700);
          if (narrow) {
            return MobileHubScaffold(
              items: items,
              page: page,
              onSelect: select,
              child: main,
            );
          }
          return TvFrame(
            child: Actions(
              actions: {DirectionalFocusIntent: _HubDirectionAction(this)},
              child: Scaffold(
                body: Row(
                  children: [
                    SizedBox(
                      width: responsiveRailWidth(context, size.maxWidth,
                          (TvDensity.of(context).railWidth < 180 ? 180.0 : TvDensity.of(context).railWidth),
                          items.map((item) => item.$1),
                          Theme.of(context).textTheme.labelSmall),
                      child: ColoredBox(
                        color: interfaceColor(
                          context,
                          InterfaceColorRole.navigation,
                          Theme.of(context).colorScheme.surfaceContainerLow,
                        ),
                        child: Focus(
                          focusNode: rail,
                          onKeyEvent: (_, e) {
                            if (isTelevision &&
                                (e is KeyDownEvent || e is KeyRepeatEvent)) {
                              final key = e.logicalKey;
                              if (key == LogicalKeyboardKey.arrowUp ||
                                  key == LogicalKeyboardKey.arrowDown) {
                                final stops = railStops;
                                final index = stops.indexWhere(
                                  (n) =>
                                      n == FocusManager.instance.primaryFocus,
                                );
                                if (index >= 0) {
                                  final next =
                                      index +
                                      (key == LogicalKeyboardKey.arrowDown
                                          ? 1
                                          : -1);
                                  if (next >= 0 && next < stops.length) {
                                    stops[next].requestFocus();
                                  }
                                  return KeyEventResult.handled;
                                }
                              }
                            }
                            if (e is KeyDownEvent &&
                                e.logicalKey == LogicalKeyboardKey.arrowRight) {
                              contentFocus();
                              return KeyEventResult.handled;
                            }
                            return KeyEventResult.ignored;
                          },
                          child: ListView(
                            key: const Key('hub-sidebar'),
                            scrollCacheExtent: tvCache(2000),
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(8, 12, 8, 14),
                                child: Row(
                                  key: const Key('hub-edition-brand'),
                                  children: [
                                    Image.asset(
                                      'assets/icon/icon.png',
                                      key: const Key('bstv-navigation-logo'),
                                      width: 32,
                                      height: 32,
                                      excludeFromSemantics: true,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        BstvIdentity.name,
                                        key: const Key('bstv-navigation-title'),
                                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              for (final item in items)
                                HubNavigationButton(
                                  label: item.$1,
                                  icon: item.$2,
                                  selected: page == item.$1,
                                  onPressed: () => select(item.$1),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: main),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HubDirectionAction extends Action<DirectionalFocusIntent> {
  _HubDirectionAction(this.state);
  final _StreamingHubShellState state;
  @override
  bool isEnabled(DirectionalFocusIntent intent) =>
      !intent.ignoreTextFields ||
      FocusManager.instance.primaryFocus?.context?.widget is! EditableText;

  @override
  Object? invoke(DirectionalFocusIntent intent) {
    final from = FocusManager.instance.primaryFocus;
    if (from == null) return null;
    final wasRail = state.rail.descendants.contains(from);
    from.focusInDirection(intent.direction);
    scheduleMicrotask(() {
      if (!state.mounted) return;
      final to = FocusManager.instance.primaryFocus;
      if (to == null || to == from) return;
      final inRail = state.rail.descendants.contains(to);
      if (!wasRail && inRail) {
        if (isTelevision) {
          if (state.content.traversalDescendants.contains(from)) {
            state.last[state.page] = from;
          }
          state.selectedRailFocus();
          return;
        }
        state.last[state.page] = from;
        state.rail.descendants
            .where(
              (n) =>
                  n.canRequestFocus &&
                  n.context
                          ?.findAncestorWidgetOfExactType<HubNavigationButton>()
                          ?.label ==
                      state.page,
            )
            .firstOrNull
            ?.requestFocus();
      } else if (wasRail && !inRail) {
        state.contentFocus();
      }
    });
    return null;
  }
}

class HubNavigationButton extends StatelessWidget {
  const HubNavigationButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onPressed,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    child: Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (f) {
        if (f) {
          Scrollable.ensureVisible(
            context,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            duration: const Duration(milliseconds: 100),
          );
        }
      },
      child: Material(
        color: selected
            ? Theme.of(context).colorScheme.primaryContainer
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: Tooltip(
          message: label,
          excludeFromSemantics: true,
          child: InkWell(
            key: ValueKey('hub-nav-$label'),
            autofocus: label == 'Home',
            borderRadius: BorderRadius.circular(8),
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: 56 * TvDensity.of(context).factor,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                child: AdaptiveNavigationContent(
                  label: label, icon: icon, iconSize: 21,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

List<Item> hubItems(
  LibraryModel m,
  String source, {
  ItemType type = ItemType.movie,
  String? category,
  int limit = 24,
}) =>
    dashboardSourceItems(
      m,
      DashboardInstance(
        id: 'hub-query',
        kind: type == ItemType.series
            ? DashboardKind.series
            : DashboardKind.movies,
        sort: source,
        categoryId: category,
        maxItems: limit,
      ),
      m.allPlaylists ? null : m.account?.id,
    ) ??
    [];

List<Item> hubHistory(LibraryModel m, {ItemType? type}) => Item.fromRows(
  m.db.raw.select(
    'SELECT item.* FROM history h JOIN item ON item.accountId=h.accountId AND item.type=h.type AND item.streamId=h.streamId WHERE (? IS NULL OR item.accountId=?) AND item.type IN (\'movie\',\'series\') AND (? IS NULL OR item.type=?) ORDER BY h.updated DESC LIMIT 24',
    [
      m.allPlaylists ? null : m.account?.id,
      m.allPlaylists ? null : m.account?.id,
      type?.name,
      type?.name,
    ],
  ),
);

class StreamingHome extends StatelessWidget {
  const StreamingHome({super.key, required this.onBrowse});
  final ValueChanged<String> onBrowse;
  @override
  Widget build(BuildContext context) {
    final m = context.watch<LibraryModel>();
    if (m.prefs.bstvTheme.interface.homeRows)
      return ConfigurableHomeRows(onBrowse: onBrowse);
    final library = m.organizedLibrary;
    final watched = library.titles.where((t) => t.started).toList()
      ..sort((a, b) => b.lastWatched!.compareTo(a.lastWatched!));
    final because = watched.isEmpty
        ? <Item>[]
        : discover(
            library.titles,
            const DiscoveryFilter(),
            because: watched.first,
          ).take(24).map((r) => r.title.item).toList();
    final rows = <(String, List<Item>)>[
      (
        'Continue Watching',
        [
          ...m.continueMovies,
          ...m.continueSeries,
        ].map((e) => e.item).take(24).toList(),
      ),
      ('Recently Added Movies · import order', hubItems(m, 'recentMovies')),
      (
        'Recently Added Series · import order',
        hubItems(m, 'recentSeries', type: ItemType.series),
      ),
      if (watched.isNotEmpty)
        ('Because You Watched ${watched.first.item.name}', because),
      (
        'Watchlist',
        library.titles
            .where((t) => t.watchlisted)
            .take(24)
            .map((t) => t.item)
            .toList(),
      ),
      ('Watch History', hubHistory(m)),
      ('Favorite Movies', hubItems(m, 'favoriteMovies')),
      ('Favorite Series', hubItems(m, 'favoriteSeries', type: ItemType.series)),
      ('Provider Top Rated · not popularity', hubItems(m, 'rating')),
      ('Local Genre Recommendations', hubItems(m, 'recommended')),
    ].where((r) => r.$2.isNotEmpty).toList();
    final featured = hubItems(m, 'featuredMovies', limit: 3);
    return CustomScrollView(
      key: const PageStorageKey('streaming-home'),
      scrollCacheExtent: tvCache(720),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final label in [
                  'Movies',
                  'Series',
                  'Favorites',
                  'Downloads',
                  'Collections',
                  'Movie Franchises',
                  'Discover & Surprise Me',
                ])
                  ActionChip(
                    label: Text(label),
                    onPressed: () => onBrowse(switch (label) {
                      'Collections' => 'Library:collections',
                      'Movie Franchises' => 'Library:franchises',
                      'Discover & Surprise Me' => 'Library:discover',
                      _ => label,
                    }),
                  ),
              ],
            ),
          ),
        ),
        if (featured.isNotEmpty)
          SliverToBoxAdapter(child: HubHero(items: featured)),
        if (rows.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Your library is ready. Add a source in Settings to fill these shelves.',
              ),
            ),
          ),
        SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (context, i) => HubShelf(
            title: rows[i].$1,
            items: rows[i].$2,
            onSeeAll: () => onBrowse(homeSectionDestination(rows[i].$1)),
          ),
        ),
        if (m.prefs.bstvTheme.layouts.isEmpty &&
            !m.prefs.bstvTheme.interface.homeRows)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: TextButton.icon(
                icon: const Icon(Icons.dashboard_customize_outlined),
                label: const Text('Enable editable Home rows'),
                onPressed: () => m.applyBstvTheme(
                  m.prefs.bstvTheme.withInterface(
                    m.prefs.bstvTheme.interface.copyWith(homeRows: true),
                  ),
                ),
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: TextButton(
              onPressed: () => onBrowse('Customize'),
              child: const Text(
                'Appearance, layouts and TV density in Settings',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class HubHero extends StatelessWidget {
  const HubHero({
    super.key,
    required this.items,
    this.minHeight = 0,
    this.backgroundOverride,
  });
  final double minHeight;
  final Color? backgroundOverride;
  final List<Item> items;
  @override
  Widget build(BuildContext context) => CinematicHero(
    items: items,
    minHeight: minHeight,
    backgroundOverride: backgroundOverride,
  );
}

class HubShelf extends StatelessWidget {
  const HubShelf({
    super.key,
    required this.title,
    required this.items,
    this.onSeeAll,
    this.instance,
  });
  final DashboardInstance? instance;
  final String title;
  final List<Item> items;
  final VoidCallback? onSeeAll;
  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final prefs = context.watch<LibraryModel>().prefs;
    final design = VisualDesign.of(context);
    final baseWidth =
        design.posterWidth *
        design.densityFor(
          prefs.effectiveLayout(MediaQuery.sizeOf(context).shortestSide),
          televisionDensity: TvDensity.scale(
            prefs.bstvTheme.interface.tvDensity,
          ),
        );
    final landscape = instance?.displayStyle == 'landscape';
    final aspect = landscape ? 16 / 9 : 2 / 3;
    final width =
        (baseWidth * ((instance?.height ?? 330) / 330) * (landscape ? 1.65 : 1))
            .clamp(80.0, 480.0);
    final m = context.watch<LibraryModel>();
    final progress = {
      for (final e in [...m.continueMovies, ...m.continueSeries]) e.item.id: e,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: HomeSectionHeading(title: title, onPressed: onSeeAll),
                ),
                if (onSeeAll != null)
                  TextButton(onPressed: onSeeAll, child: const Text('See All')),
              ],
            ),
          ),
          SizedBox(
            height: mediaShelfHeight(context, width, aspectRatio: aspect),
            child: ListView.separated(
              key: PageStorageKey(title),
              scrollCacheExtent: tvCache(1000),
              padding: const EdgeInsets.all(12),
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) => SizedBox(
                width: width,
                child: Column(
                  children: [
                    Expanded(
                      child: PosterCell(
                        item: items[i],
                        artworkAspect: aspect,
                        entry: progress[items[i].id],
                      ),
                    ),
                    if (instance?.showSourceRating != false)
                      if (double.tryParse('${items[i].rating}')
                          case final rating? when rating > 0 && rating <= 10)
                        Text(
                          '★ ${items[i].rating}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Full, vertically scrollable VOD catalogue. Home retains its curated shelves.
class StreamingBrowse extends StatelessWidget {
  const StreamingBrowse({super.key, required this.type});
  final ItemType type;

  @override
  Widget build(BuildContext context) => BrowseScreen(type: type, fullCatalog: true);
}

/// A vertical streaming composition backed by the existing dashboard editor.
/// Logical width/indent are responsive; height controls artwork size. Text can
/// expand beyond the logical row height rather than being clipped.
class ConfigurableHomeRows extends StatelessWidget {
  const ConfigurableHomeRows({super.key, required this.onBrowse});
  final ValueChanged<String> onBrowse;
  @override
  Widget build(BuildContext context) {
    final m = context.watch<LibraryModel>();
    final theme = m.prefs.bstvTheme;
    return LayoutBuilder(
      builder: (context, c) {
        final layout = theme.layoutFor(
          m.prefs.dashboardLayoutDevice(
            c.maxWidth,
            MediaQuery.sizeOf(context).shortestSide,
          ),
        );
        final rows = layout.widgets.where((w) => w.visible).toList()
          ..sort((a, b) {
            final y = a.y.compareTo(b.y);
            return y != 0 ? y : a.x.compareTo(b.x);
          });
        return CustomScrollView(
          key: const PageStorageKey('streaming-home'),
          scrollCacheExtent: tvCache(720),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(theme.interface.spacing),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final link in [
                      ('Live TV', 'Live TV'),
                      ('DVR', 'DVR'),
                      ('Downloads', 'Downloads'),
                      ('Movies', 'Movies'),
                      ('Series', 'Series'),
                      ('Favorites', 'Favorites'),
                      ('Collections', 'Library:collections'),
                      ('Movie Franchises', 'Library:franchises'),
                      ('Discover & Surprise Me', 'Library:discover'),
                    ])
                      ActionChip(
                        label: Text(link.$1),
                        onPressed: () => onBrowse(link.$2),
                      ),
                    ActionChip(
                      label: const Text('Edit Home rows'),
                      onPressed: () => onBrowse('Customize:dashboard'),
                    ),
                  ],
                ),
              ),
            ),
            if (rows.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'All Home rows are hidden. Open Settings → Dashboard to add or enable rows.',
                  ),
                ),
              ),
            SliverList.builder(
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final row = rows[index];
                return Padding(
                  key: ValueKey('home-row-${row.id}'),
                  padding: EdgeInsetsDirectional.only(
                    start: row.x / layout.canvasWidth * c.maxWidth,
                    bottom: theme.interface.spacing,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: SizedBox(
                      width: row.width / layout.canvasWidth * c.maxWidth,
                      child: _row(context, m, row),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _row(BuildContext context, LibraryModel m, DashboardInstance row) {
    final media =
        row.kind == DashboardKind.movies ||
        row.kind == DashboardKind.series ||
        row.kind == DashboardKind.featured;
    if (!media || !const {'carousel', 'landscape'}.contains(row.displayStyle)) {
      return DashboardPanel(
        instance: row,
        constrainArtwork: true,
        onNavigate: (index) => onBrowse(switch (index) {
          1 => 'Live TV',
          2 => BstvIdentity.name == 'GET ETV' ? 'Live TV' : 'Guide',
          3 => 'Movies',
          4 => 'Series',
          5 => 'Downloads',
          6 => 'DVR',
          _ => 'Library',
        }),
      );
    }
    final account = row.sourceScope == 'all' || m.allPlaylists
        ? null
        : m.account?.id;
    final items =
        dashboardSourceItems(m, row, account) ??
        [
          for (final data in m.db.raw.select(
            'SELECT * FROM item WHERE type=? AND (? IS NULL OR accountId=?) AND (? IS NULL OR categoryId=?) ORDER BY ${row.sort == 'random'
                ? 'RANDOM()'
                : row.sort == 'name'
                ? 'name COLLATE NOCASE'
                : 'id DESC'} LIMIT ?',
            [
              row.kind == DashboardKind.series ? 'series' : 'movie',
              account,
              account,
              row.categoryId,
              row.categoryId,
              row.maxItems,
            ],
          ))
            Item.fromRow(data),
        ];
    final visible = m.categoryFilter
        .visible(items, m.db.raw)
        .take(row.maxItems)
        .toList();
    if (row.kind == DashboardKind.featured && visible.isNotEmpty)
      return Padding(
        padding: EdgeInsets.all(row.padding),
        child: HubHero(
          items: visible,
          minHeight: row.height,
          backgroundOverride: row.backgroundArgb == null
              ? null
              : Color(row.backgroundArgb!),
        ),
      );
    final title = row.title?.isNotEmpty == true
        ? row.title!
        : DashboardRegistry.definitions[row.kind]!.title;
    return Container(
      padding: EdgeInsets.all(row.padding),
      decoration: BoxDecoration(
        color: row.backgroundArgb == null
            ? interfaceColor(
                context,
                InterfaceColorRole.widgetBackground,
                Theme.of(context).colorScheme.surfaceContainerLow,
              )
            : Color(row.backgroundArgb!),
        borderRadius: BorderRadius.circular(m.prefs.bstvTheme.interface.radius),
      ),
      child: visible.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HomeSectionHeading(
                  title: title,
                  onPressed: () => onBrowse(homeSectionDestination(title)),
                ),
                Text(
                  row.sort == 'because'
                      ? 'Watch a title to discover related items from your local library.'
                      : 'No matching items in the selected playlist and category.',
                ),
              ],
            )
          : HubShelf(
              title: title,
              items: visible,
              instance: row,
              onSeeAll: () => onBrowse(homeSectionDestination(title)),
            ),
    );
  }
}
