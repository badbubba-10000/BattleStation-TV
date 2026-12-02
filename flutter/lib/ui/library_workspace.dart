import 'entertainment_studio.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/bstv/identity.dart';
import 'package:iptvmac/bstv/visual_design.dart';

import 'tv_density.dart';

import 'package:iptvmac/core/library_organizer.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/core/natural_sort.dart';
import 'package:iptvmac/downloads/downloads_model.dart';
import 'package:iptvmac/l10n/app_localizations.dart';

import 'artwork.dart';
import 'browse_screen.dart';
import 'downloads_screen.dart';
import 'discovery_screen.dart';
import 'item_views.dart';
import 'library_actions.dart';
import 'play.dart';
import 'section_workspace.dart';
import 'settings_screen.dart' show confirm;
import 'tv.dart';

class OrganizedLibraryScreen extends StatelessWidget {
  const OrganizedLibraryScreen({super.key, this.initialSection});
  final String? initialSection;
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>(), data = model.organizedLibrary;
    WorkspaceSection section(
      String id,
      String label,
      IconData icon,
      String description,
      WidgetBuilder builder, [
      int? count,
    ]) => WorkspaceSection(
      id: id,
      label: label,
      icon: Badge(
        isLabelVisible: count != null && count > 0,
        label: Text('$count'),
        child: Icon(icon),
      ),
      description: description,
      builder: builder,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).tabLibrary),
        actions: [
          if (context.watch<DownloadsModel>().enabled)
            IconButton(
              key: const Key('downloads-action'),
              tooltip: 'Downloads',
              icon: const Icon(Icons.download_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const DownloadsScreen(),
                ),
              ),
            ),
          const PlaylistMenu(),
        ],
      ),
      body: SectionWorkspace(
        initialId: initialSection,
        activeOnly: true,
        sections: [
          section(
            'overview',
            'Library Overview',
            Icons.video_library_outlined,
            'Your saved titles and actual local viewing activity.',
            (_) => _LibraryOverview(data: data),
          ),
          section(
            'discover',
            'Discover',
            Icons.explore_outlined,
            'Local filters, Because You Watched recommendations and Surprise Me.',
            (_) => DiscoveryPanel(data: data),
          ),
          section(
            'favorites',
            'Favorites',
            Icons.star_outline,
            'Favorites remain separate from your watchlist.',
            (_) => _TitlePanel(data: data, kind: 'favorites'),
          ),
          section(
            'watchlist',
            'Watchlist',
            Icons.bookmark_outline,
            'Movies and series saved for later, scoped to the selected playlist.',
            (_) => _TitlePanel(data: data, kind: 'watchlist'),
            data.titles.where((t) => t.watchlisted).length,
          ),
          section(
            'collections',
            'Collections',
            Icons.collections_bookmark_outlined,
            'Your provider-specific collections. Removing one never removes media.',
            (_) => _CollectionBrowser(data: data),
            data.collections.length,
          ),
          section(
            'franchises',
            'Movie Franchises',
            Icons.movie_filter_outlined,
            'Cached provider associations and clearly labeled, reviewable title suggestions.',
            (_) => _CollectionBrowser(data: data, franchises: true),
            data.franchises.length,
          ),
          section(
            'continue',
            'Continue Watching',
            Icons.play_circle_outline,
            'Resume actual saved positions; hidden or manually completed titles stay out.',
            (_) => _TitlePanel(data: data, kind: 'continue'),
          ),
          section(
            'recent-movies',
            'Recently Watched Movies',
            Icons.history,
            'Ordered by actual saved movie activity.',
            (_) => _TitlePanel(data: data, kind: 'recent-movies'),
          ),
          section(
            'recent-series',
            'Recently Watched Series',
            Icons.history_edu,
            'Series activity includes cached episode history.',
            (_) => _TitlePanel(data: data, kind: 'recent-series'),
          ),
          section(
            'completed',
            'Completed',
            Icons.task_alt,
            'Watched movies, manual marks and series with all cached episodes watched.',
            (_) => _TitlePanel(data: data, kind: 'completed'),
          ),
          section(
            'unwatched',
            'Unwatched',
            Icons.radio_button_unchecked,
            'Available titles without recorded viewing or a manual watched mark.',
            (_) => _TitlePanel(data: data, kind: 'unwatched'),
          ),
          section(
            'unfinished',
            'Unfinished',
            Icons.timelapse,
            'Started titles that are not completed, including titles hidden from Continue.',
            (_) => _TitlePanel(data: data, kind: 'unfinished'),
          ),
          section(
            'entertainment',
            'Entertainment Studio',
            Icons.auto_awesome,
            'Smart collections, named watchlists, metadata and local management.',
            (_) => const EntertainmentStudio(),
          ),
        ],
      ),
    );
  }
}

class _LibraryOverview extends StatelessWidget {
  const _LibraryOverview({required this.data});
  final OrganizedLibrary data;
  @override
  Widget build(BuildContext context) {
    final m = context.watch<LibraryModel>(), l = AppLocalizations.of(context);
    final continuing = [...m.continueMovies, ...m.continueSeries];
    final favoriteTitles = data.titles
        .where((t) => m.isFavorite(t.item))
        .toList();
    final channels = BstvIdentity.name == 'GET ETV'
        ? <Item>[]
        : (m.favoriteItems[ItemType.live] ?? <Item>[]);
    final favorites = favoriteTitles.length + channels.length;
    final personal =
        data.titles.any(
          (t) => t.watchlisted || t.started || t.manuallyWatched,
        ) ||
        favorites > 0 ||
        data.collections.isNotEmpty;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (continuing.isNotEmpty)
          ContinueShelf(entries: continuing, autofocus: false),
        if (!personal)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.libraryEmpty,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(l.libraryEmptyHint),
                const Text(
                  'Save a movie or series to your watchlist, or create a collection.',
                ),
              ],
            ),
          ),
        for (final channel in channels.take(5))
          ChannelRow(item: channel, zapList: channels),
        if (favoriteTitles.isNotEmpty)
          _OverviewShelf(
            label: l.catFavorites,
            titles: favoriteTitles.take(12).toList(),
          ),
        if (data.titles.any((t) => t.watchlisted))
          _OverviewShelf(
            label: 'Watchlist',
            titles: data.titles.where((t) => t.watchlisted).take(12).toList(),
          ),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final pair in [
              ('Available movies / series', data.titles.length),
              ('Watchlist', data.titles.where((t) => t.watchlisted).length),
              ('Collections', data.collections.length),
              ('Favorites', favorites),
              ('Completed', data.titles.where((t) => t.completed).length),
            ])
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    '${pair.$1}\n${pair.$2}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
          ],
        ),
        for (final collection in data.collections.take(4))
          Card(
            child: ListTile(
              title: Text(collection.name),
              subtitle: Text('${collection.available.length} available titles'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      CollectionDetails(collectionId: collection.id),
                ),
              ),
            ),
          ),
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text(
            'Use the category navigation to browse saved titles, collections and viewing activity. Series completion refers to cached episodes, not unimported seasons.',
          ),
        ),
      ],
    );
  }
}

class _OverviewShelf extends StatelessWidget {
  const _OverviewShelf({required this.label, required this.titles});
  final String label;
  final List<LibraryTitle> titles;
  @override
  Widget build(BuildContext context) {
    final model = context.read<LibraryModel>(),
        design = VisualDesign.of(context);
    final width =
        design.posterWidth *
        design.densityFor(
          model.prefs.effectiveLayout(MediaQuery.sizeOf(context).shortestSide),
          televisionDensity: TvDensity.scale(
            model.prefs.bstvTheme.interface.tvDensity,
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        SizedBox(
          height: width * 1.5 + MediaQuery.textScalerOf(context).scale(80),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: titles.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => SizedBox(
              width: width,
              child: PosterCell(item: titles[i].item),
            ),
          ),
        ),
      ],
    );
  }
}

class _TitlePanel extends StatefulWidget {
  const _TitlePanel({required this.data, required this.kind});
  final OrganizedLibrary data;
  final String kind;
  @override
  State<_TitlePanel> createState() => _TitlePanelState();
}

class _TitlePanelState extends State<_TitlePanel> {
  String query = '', type = 'All', order = 'Name', view = 'Posters';
  bool descending = false;
  Timer? debounce;
  final search = TextEditingController();
  OrganizedLibrary? cachedSource;
  Object? cachedOptions;
  List<LibraryTitle> cached = [];
  @override
  void initState() {
    super.initState();
    if (widget.kind.startsWith('recent')) {
      order = 'Recent';
      descending = true;
    }
  }

  @override
  void dispose() {
    debounce?.cancel();
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = context.watch<LibraryModel>();
    final continuing = {
      for (final e in [...m.continueMovies, ...m.continueSeries]) e.item.id!: e,
    };
    final options = (widget.kind, query, type, order, descending);
    if (!identical(cachedSource, widget.data) || cachedOptions != options) {
      cachedSource = widget.data;
      cachedOptions = options;
      cached = widget.data.titles
          .where(
            (t) => switch (widget.kind) {
              'favorites' => m.isFavorite(t.item),
              'watchlist' => t.watchlisted,
              'completed' => t.completed,
              'unwatched' => !t.started && !t.completed,
              'unfinished' => t.started && !t.completed,
              'recent-movies' => t.item.type == ItemType.movie && t.started,
              'recent-series' => t.item.type == ItemType.series && t.started,
              'continue' => continuing.containsKey(t.item.id),
              _ => true,
            },
          )
          .where(
            (t) =>
                (type == 'All' || t.item.type.name == type.toLowerCase()) &&
                t.item.name.toLowerCase().contains(query.toLowerCase()),
          )
          .toList();
      cached.sort((a, b) {
        // Unknown metadata stays last in either direction.
        if (order == 'Year' && (a.year == null || b.year == null)) {
          if (a.year == null && b.year != null) return 1;
          if (b.year == null && a.year != null) return -1;
        }
        if (order == 'Rating' && (a.rating == null || b.rating == null)) {
          if (a.rating == null && b.rating != null) return 1;
          if (b.rating == null && a.rating != null) return -1;
        }
        final n = switch (order) {
          'Recent' => (a.lastWatched ?? DateTime(1970)).compareTo(
            b.lastWatched ?? DateTime(1970),
          ),
          'Year' => (a.year ?? 0).compareTo(b.year ?? 0),
          'Rating' => (a.rating ?? 0).compareTo(b.rating ?? 0),
          _ => compareNames(a.item.name, b.item.name),
        };
        return (descending ? -n : n) != 0
            ? (descending ? -n : n)
            : compareNames(a.item.name, b.item.name);
      });
    }
    final live =
        widget.kind == 'favorites' &&
            BstvIdentity.name != 'GET ETV' &&
            type == 'All'
        ? (m.favoriteItems[ItemType.live] ?? <Item>[])
              .where((i) => i.name.toLowerCase().contains(query.toLowerCase()))
              .toList()
        : <Item>[];
    Widget choice(
      String value,
      List<String> values,
      ValueChanged<String> change,
    ) => DropdownButton<String>(
      value: value,
      items: [
        for (final s in values) DropdownMenuItem(value: s, child: Text(s)),
      ],
      onChanged: (v) {
        if (v != null) setState(() => change(v));
      },
    );
    final tools = Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          TvEditable(
            builder: (_, node, readOnly, done) => TextField(
              key: const Key('library-search'),
              controller: search,
              focusNode: node,
              readOnly: readOnly,
              onSubmitted: (_) => done(),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'Filter titles',
              ),
              onChanged: (v) {
                debounce?.cancel();
                debounce = Timer(const Duration(milliseconds: 160), () {
                  if (mounted) setState(() => query = v);
                });
              },
            ),
          ),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              choice(type, ['All', 'Movie', 'Series'], (v) => type = v),
              choice(order, [
                'Name',
                'Recent',
                'Year',
                'Rating',
              ], (v) => order = v),
              IconButton(
                tooltip: descending ? 'Descending' : 'Ascending',
                onPressed: () => setState(() => descending = !descending),
                icon: Icon(
                  descending ? Icons.arrow_downward : Icons.arrow_upward,
                ),
              ),
              choice(view, [
                'Posters',
                'Shelf',
                'Compact list',
                'Detailed list',
                'Landscape cards',
              ], (v) => view = v),
              Text('${cached.length + live.length} titles'),
              if (widget.kind.startsWith('recent') && cached.isNotEmpty)
                TextButton.icon(
                  icon: const Icon(Icons.history_toggle_off),
                  label: const Text('Clear visible history & progress'),
                  onPressed: () async {
                    final selected = [...cached];
                    if (await confirm(
                          context,
                          title: 'Clear viewing history',
                          message:
                              'Clear history and progress for these ${selected.length} visible titles and their cached episodes? Media files, favorites and collections stay.',
                          action: 'Clear history',
                        ) &&
                        context.mounted) {
                      await changeLibrary(
                        context,
                        () => m.editLibrary((d) {
                          for (final t in selected) {
                            LibraryOrganizer.clearTitleHistory(d, t.item);
                          }
                        }),
                      );
                    }
                  },
                ),
            ],
          ),
        ],
      ),
    );
    return CustomScrollView(
      scrollCacheExtent: tvCache(1200),
      slivers: [
        SliverToBoxAdapter(child: tools),
        if (cached.isEmpty && live.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No matching titles. Save titles from their details or change your filters.',
              ),
            ),
          ),
        if (view == 'Posters')
          PosterGridSliver(
            items: [for (final t in cached) t.item],
            entries: widget.kind == 'continue' ? continuing : const {},
          ),
        if (view == 'Shelf')
          SliverToBoxAdapter(
            child: SizedBox(
              height: 310,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(12),
                itemCount: cached.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => SizedBox(
                  width: 150,
                  child: PosterCell(
                    item: cached[i].item,
                    entry: widget.kind == 'continue'
                        ? continuing[cached[i].item.id]
                        : null,
                  ),
                ),
              ),
            ),
          ),
        if (view != 'Posters' && view != 'Shelf')
          SliverList.builder(
            itemCount: cached.length,
            itemBuilder: (_, i) => LibraryTitleCard(
              title: cached[i],
              detailed: view == 'Detailed list',
              landscape: view == 'Landscape cards',
              onOpen:
                  widget.kind == 'continue' &&
                      continuing[cached[i].item.id] != null
                  ? () => resumeEntry(context, continuing[cached[i].item.id]!)
                  : null,
            ),
          ),
        if (live.isNotEmpty) ChannelListSliver(items: live),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

class LibraryTitleCard extends StatelessWidget {
  const LibraryTitleCard({
    super.key,
    required this.title,
    this.detailed = false,
    this.landscape = false,
    this.onOpen,
    this.extra = const [],
    this.onExtra,
  });
  final LibraryTitle title;
  final bool detailed, landscape;
  final VoidCallback? onOpen;
  final List<PopupMenuEntry<String>> extra;
  final ValueChanged<String>? onExtra;
  @override
  Widget build(BuildContext context) {
    final metadata = [
      title.item.type == ItemType.series ? 'Series' : 'Movie',
      if (title.year != null) '${title.year}',
      if (title.rating != null) '★ ${title.rating!.toStringAsFixed(1)}',
      title.progressLabel,
      if (title.watchlisted) 'In watchlist',
    ];
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen ?? () => openItem(context, title.item),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (landscape)
                SizedBox(
                  height: 150,
                  width: double.infinity,
                  child: ArtworkImage(
                    url:
                        artUri(title.info?.backdropURL?.toString()) ??
                        artUri(title.item.icon),
                    fit: title.info?.backdropURL == null
                        ? BoxFit.contain
                        : BoxFit.cover,
                    placeholder: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xff142c40), Color(0xff0c1425)],
                        ),
                      ),
                    ),
                  ),
                ),
              Row(
                children: [
                  if (!landscape)
                    SizedBox(
                      width: 48,
                      height: 72,
                      child: PosterImage(
                        name: title.item.name,
                        url: artUri(title.item.icon),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title.item.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          metadata.join(' · '),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  LibraryItemMenu(
                    item: title.item,
                    extra: extra,
                    onExtra: onExtra,
                  ),
                ],
              ),
              if (detailed && title.info?.plot != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    title.info!.plot!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              if (title.started || title.manuallyWatched)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: LinearProgressIndicator(
                    value: title.completed ? 1 : title.fraction,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CollectionBrowser extends StatelessWidget {
  const _CollectionBrowser({required this.data, this.franchises = false});
  final OrganizedLibrary data;
  final bool franchises;
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>();
    final count = franchises ? data.franchises.length : data.collections.length;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Text(
                  franchises
                      ? 'Only locally available movies are grouped. No missing titles are invented.'
                      : 'Collections stay within one provider account.',
                ),
                if (franchises && data.excludedCount > 0)
                  TextButton.icon(
                    icon: const Icon(Icons.restore),
                    label: Text(
                      'Restore ${data.excludedCount} excluded associations',
                    ),
                    onPressed: () async {
                      if (await confirm(
                            context,
                            title: 'Restore excluded associations?',
                            message: 'Restore hidden franchise associations in the selected provider scope? Custom collections and media stay.',
                            action: 'Restore',
                          ) &&
                          context.mounted) {
                        await changeLibrary(
                          context,
                          () => model.editLibrary(
                            (d) => LibraryOrganizer.restoreExclusions(
                              d,
                              accountId: model.playlist?.id,
                            ),
                          ),
                        );
                      }
                    },
                  ),
                if (!franchises)
                  FilledButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Create collection'),
                    onPressed: () async {
                      int? account = model.playlist?.id;
                      account ??= await showDialog<int>(
                        context: context,
                        builder: (c) => SimpleDialog(
                          title: const Text('Choose provider account'),
                          children: [
                            for (final a in model.accounts)
                              SimpleDialogOption(
                                onPressed: () => Navigator.pop(c, a.id),
                                child: Text(a.name),
                              ),
                          ],
                        ),
                      );
                      if (account == null || !context.mounted) return;
                      final value = await collectionNameDialog(context);
                      if (value != null && context.mounted) {
                        await changeLibrary(
                          context,
                          () => model.editLibrary(
                            (db) => LibraryOrganizer.createCollection(
                              db,
                              account!,
                              value.$1,
                              description: value.$2,
                            ),
                          ),
                        );
                      }
                    },
                  ),
              ],
            ),
          ),
        ),
        if (count == 0)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                franchises
                    ? 'No reliable cached collection associations or unambiguous sequel-title suggestions yet. You can build any franchise as a custom collection.'
                    : 'No collections yet. Create one, then add movies and series from their details.',
              ),
            ),
          ),
        SliverList.builder(
          itemCount: count,
          itemBuilder: (context, index) {
            final group = franchises ? data.franchises[index] : null,
                collection = franchises ? null : data.collections[index];
            final titles = group?.titles ?? collection!.available;
            return Card(
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: ListTile(
                leading: const Icon(Icons.collections_bookmark_outlined),
                title: Text(group?.name ?? collection!.name),
                subtitle: Text(
                  '${titles.length} available · ${titles.where((t) => t.completed).length} watched${group != null ? ' · ${group.metadata ? 'Provider metadata' : 'Title suggestion — review'}' : ''}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => CollectionDetails(
                      collectionId: collection?.id,
                      group: group,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class CollectionDetails extends StatefulWidget {
  const CollectionDetails({super.key, this.collectionId, this.group});
  final String? collectionId;
  final FranchiseGroup? group;
  @override
  State<CollectionDetails> createState() => _CollectionDetailsState();
}

class _CollectionDetailsState extends State<CollectionDetails> {
  String order = 'Custom';
  bool descending = false;
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>(), data = model.organizedLibrary;
    final collection = data.collections
        .where((c) => c.id == widget.collectionId)
        .firstOrNull;
    final originalGroup = widget.group;
    final group = originalGroup == null
        ? null
        : data.franchises
              .where(
                (g) =>
                    g.id == originalGroup.id &&
                    g.accountId == originalGroup.accountId,
              )
              .firstOrNull;
    if (collection == null && group == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Collection')),
        body: const Center(
          child: Text('This collection is no longer available.'),
        ),
      );
    }
    final members =
        collection?.members ??
        [
          for (final t in group!.titles)
            CollectionMember(t.item.type, t.item.streamId, t.item.name, t),
        ];
    if (order == 'Release date' &&
        !members.any((m) => m.title?.releaseOrder != null)) {
      order = 'Name';
    }
    if (order == 'Rating' && !members.any((m) => m.title?.rating != null)) {
      order = 'Name';
    }
    if ((order == 'Runtime shortest' || order == 'Runtime longest') &&
        !members.any((m) => m.title?.info?.durationMinutes != null)) {
      order = 'Name';
    }
    final ordered = [...members];
    if (order != 'Custom') {
      ordered.sort((a, b) {
        if (order == 'Release date' &&
            (a.title?.releaseOrder == null || b.title?.releaseOrder == null)) {
          if (a.title?.releaseOrder == null && b.title?.releaseOrder != null) {
            return 1;
          }
          if (b.title?.releaseOrder == null && a.title?.releaseOrder != null) {
            return -1;
          }
        }
        int n;
        if (order == 'Release date') {
          n = (a.title?.releaseOrder ?? '').compareTo(
            b.title?.releaseOrder ?? '',
          );
        } else if (order == 'Rating') {
          final av = a.title?.rating, bv = b.title?.rating;
          if (av == null || bv == null) {
            if (av == null && bv != null) return 1;
            if (bv == null && av != null) return -1;
            n = 0;
          } else {
            n = bv.compareTo(av);
          }
        } else if (order == 'Runtime shortest' || order == 'Runtime longest') {
          final av = a.title?.info?.durationMinutes,
              bv = b.title?.info?.durationMinutes;
          if (av == null || bv == null) {
            if (av == null && bv != null) return 1;
            if (bv == null && av != null) return -1;
            n = 0;
          } else {
            n = av.compareTo(bv);
            if (order == 'Runtime longest') n = -n;
          }
        } else {
          n = compareNames(a.label, b.label);
        }
        return descending ? -n : n;
      });
    }
    final titles = members.map((m) => m.title).nonNulls.toList(),
        watched = titles.where((t) => t.completed).length;
    final viewingProgress = titles.isEmpty
        ? 0.0
        : titles.fold<double>(
                0,
                (sum, t) => sum + (t.completed ? 1 : t.fraction),
              ) /
              titles.length;
    final cover = collection?.artwork ?? titles.firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(collection?.name ?? group!.name),
        actions: [
          if (collection != null)
            PopupMenuButton<String>(
              tooltip: 'Collection options',
              onSelected: (value) async {
                if (value == 'edit') {
                  final result = await collectionNameDialog(
                    context,
                    name: collection.name,
                    description: collection.description,
                  );
                  if (result != null && context.mounted) {
                    await changeLibrary(
                      context,
                      () => model.editLibrary(
                        (d) => LibraryOrganizer.renameCollection(
                          d,
                          collection.id,
                          result.$1,
                          result.$2,
                        ),
                      ),
                    );
                  }
                } else if (await confirm(
                      context,
                      title: 'Delete collection?',
                      message: 'Remove this collection only? Movies, series, downloads, favorites and viewing history stay.',
                      action: 'Delete collection',
                    ) &&
                    context.mounted) {
                  await changeLibrary(
                    context,
                    () => model.editLibrary(
                      (d) =>
                          LibraryOrganizer.deleteCollection(d, collection.id),
                    ),
                  );
                  if (context.mounted) Navigator.pop(context);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'edit',
                  child: Text('Rename / edit description'),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text('Delete collection'),
                ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          _DetailsRegion(
            fraction: .42,
            child: Card(
              clipBehavior: Clip.antiAlias,
              margin: const EdgeInsets.all(12),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ArtworkImage(
                      url:
                          artUri(cover?.info?.backdropURL?.toString()) ??
                          artUri(cover?.item.icon),
                      fit: cover?.info?.backdropURL == null
                          ? BoxFit.contain
                          : BoxFit.cover,
                      placeholder: const ColoredBox(color: Color(0xff13263b)),
                    ),
                  ),
                  Positioned.fill(
                    child: ColoredBox(
                      color: Colors.black.withValues(alpha: .7),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          collection?.name ?? group!.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(color: Colors.white),
                        ),
                        Text(
                          collection?.description ?? group!.description,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white),
                        ),
                        Text(
                          '${titles.length} available · $watched watched · ${titles.length - watched} unwatched',
                          style: const TextStyle(color: Colors.white),
                        ),
                        if (members.length > titles.length)
                          Text(
                            '${members.length - titles.length} saved entries unavailable or hidden; playback is disabled for them.',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: viewingProgress,
                          semanticsLabel: 'Collection viewing progress',
                          semanticsValue: '${(viewingProgress * 100).round()}%',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          _DetailsRegion(
            fraction: .25,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DropdownButton<String>(
                    value: order,
                    items: [
                      for (final value in [
                        'Custom',
                        'Name',
                        if (titles.any((t) => t.releaseOrder != null))
                          'Release date',
                        if (titles.any((t) => t.rating != null)) 'Rating',
                        if (titles.any(
                          (t) => t.info?.durationMinutes != null,
                        )) ...[
                          'Runtime shortest',
                          'Runtime longest',
                        ],
                      ])
                        DropdownMenuItem(
                          value: value,
                          child: Text(
                            value == 'Custom' && collection == null
                                ? 'Provider / suggestion order'
                                : value == 'Custom'
                                ? 'Custom / Story order'
                                : value,
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => order = v);
                    },
                  ),
                  if (order != 'Custom')
                    IconButton(
                      tooltip: descending ? 'Descending' : 'Ascending',
                      icon: Icon(
                        descending ? Icons.arrow_downward : Icons.arrow_upward,
                      ),
                      onPressed: () => setState(() => descending = !descending),
                    ),
                  if (collection != null)
                    TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Add titles'),
                      onPressed: () => _addTitles(context, collection, data),
                    ),
                  if (group != null)
                    TextButton.icon(
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Save as custom collection'),
                      onPressed: () async {
                        final value = await collectionNameDialog(
                          context,
                          name: group.name,
                        );
                        if (value != null && context.mounted) {
                          await changeLibrary(
                            context,
                            () => model.editLibrary((d) {
                              final id = LibraryOrganizer.createCollection(
                                d,
                                group.accountId,
                                value.$1,
                                description: value.$2,
                              );
                              for (final t in titles) {
                                LibraryOrganizer.addToCollection(d, id, t.item);
                              }
                            }),
                          );
                        }
                      },
                    ),
                  const Text(
                    'Chronological order is unavailable without reliable metadata. Year-only dates cannot establish order within a year.',
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: collection != null && order == 'Custom'
                ? ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    itemCount: ordered.length,
                    onReorderItem: (oldIndex, newIndex) {
                      final list = [...members];
                      final member = list.removeAt(oldIndex);
                      list.insert(newIndex, member);
                      changeLibrary(
                        context,
                        () => model.editLibrary(
                          (d) => LibraryOrganizer.reorder(d, collection.id, [
                            for (final m in list) m.key,
                          ]),
                        ),
                      );
                    },
                    itemBuilder: (context, index) => _member(
                      context,
                      ordered[index],
                      index,
                      collection,
                      group,
                      reorder: true,
                    ),
                  )
                : ListView.builder(
                    itemCount: ordered.length,
                    itemBuilder: (context, index) => _member(
                      context,
                      ordered[index],
                      index,
                      collection,
                      group,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _member(
    BuildContext context,
    CollectionMember member,
    int index,
    MediaCollection? collection,
    FranchiseGroup? group, {
    bool reorder = false,
  }) {
    final model = context.read<LibraryModel>();
    final card = member.title == null
        ? Card(
            child: ListTile(
              title: Text(member.label),
              subtitle: const Text('Unavailable or hidden · Cannot play'),
              trailing: collection == null
                  ? null
                  : IconButton(
                      tooltip: 'Remove saved entry',
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () => changeLibrary(
                        context,
                        () => model.editLibrary(
                          (d) => LibraryOrganizer.removeMember(
                            d,
                            collection.id,
                            member.type,
                            member.streamId,
                          ),
                        ),
                      ),
                    ),
            ),
          )
        : LibraryTitleCard(
            title: member.title!,
            extra: [
              if (collection != null) ...[
                const PopupMenuItem(
                  value: 'extra:cover',
                  child: Text('Use as collection artwork'),
                ),
                const PopupMenuItem(
                  value: 'extra:remove',
                  child: Text('Remove from collection'),
                ),
              ],
              if (group != null)
                const PopupMenuItem(
                  value: 'extra:exclude',
                  child: Text('Exclude from this grouping'),
                ),
            ],
            onExtra: (value) => changeLibrary(
              context,
              () => model.editLibrary((d) {
                if (value == 'extra:cover') {
                  LibraryOrganizer.setArtwork(d, collection!.id, member);
                }
                if (value == 'extra:remove') {
                  LibraryOrganizer.removeMember(
                    d,
                    collection!.id,
                    member.type,
                    member.streamId,
                  );
                }
                if (value == 'extra:exclude') {
                  LibraryOrganizer.excludeFranchise(
                    d,
                    group!,
                    member.title!.item,
                  );
                }
              }),
            ),
          );
    return Row(
      key: ValueKey(member.key),
      children: [
        Expanded(child: card),
        if (reorder) ...[
          ReorderableDragStartListener(
            index: index,
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Icon(Icons.drag_handle),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Move collection item',
            onSelected: (value) {
              final all = [...collection!.members];
              final to = value == 'up' ? index - 1 : index + 1;
              if (to < 0 || to >= all.length) return;
              final entry = all.removeAt(index);
              all.insert(to, entry);
              changeLibrary(
                context,
                () => model.editLibrary(
                  (d) => LibraryOrganizer.reorder(d, collection.id, [
                    for (final m in all) m.key,
                  ]),
                ),
              );
            },
            itemBuilder: (_) => [
              if (index > 0)
                const PopupMenuItem(value: 'up', child: Text('Move up')),
              if (index < collection!.members.length - 1)
                const PopupMenuItem(value: 'down', child: Text('Move down')),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _addTitles(
    BuildContext context,
    MediaCollection collection,
    OrganizedLibrary data,
  ) async {
    final existing = {for (final m in collection.members) m.key};
    final candidates = data.titles
        .where(
          (t) =>
              t.item.accountId == collection.accountId &&
              !existing.contains('${t.item.type.name}:${t.item.streamId}'),
        )
        .toList();
    final item = await showDialog<Item>(
      context: context,
      builder: (_) => _CollectionTitlePicker(titles: candidates),
    );
    if (item != null && context.mounted) {
      final model = context.read<LibraryModel>();
      await changeLibrary(
        context,
        () => model.editLibrary(
          (d) => LibraryOrganizer.addToCollection(d, collection.id, item),
        ),
      );
    }
  }
}

class _DetailsRegion extends StatelessWidget {
  const _DetailsRegion({required this.fraction, required this.child});
  final double fraction;
  final Widget child;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * fraction,
    ),
    child: SingleChildScrollView(primary: false, child: child),
  );
}

class _CollectionTitlePicker extends StatefulWidget {
  const _CollectionTitlePicker({required this.titles});
  final List<LibraryTitle> titles;
  @override
  State<_CollectionTitlePicker> createState() => _CollectionTitlePickerState();
}

class _CollectionTitlePickerState extends State<_CollectionTitlePicker> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final titles = widget.titles
        .where((t) => t.item.name.toLowerCase().contains(query.toLowerCase()))
        .toList();
    return AlertDialog(
      title: const Text('Add movie or series'),
      content: SizedBox(
        width: 520,
        height: 400,
        child: Column(
          children: [
            TvEditable(
              builder: (_, node, readOnly, done) => TextField(
                focusNode: node,
                readOnly: readOnly,
                onSubmitted: (_) => done(),
                decoration: const InputDecoration(
                  labelText: 'Search imported titles',
                ),
                onChanged: (v) => setState(() => query = v),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: titles.length,
                itemBuilder: (_, i) => ListTile(
                  title: Text(titles[i].item.name),
                  subtitle: Text(titles[i].item.type.name),
                  onTap: () => Navigator.pop(context, titles[i].item),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
