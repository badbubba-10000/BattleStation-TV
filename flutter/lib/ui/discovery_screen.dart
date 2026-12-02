import 'package:iptvmac/core/entertainment_evolution.dart';
import 'package:iptvmac/ui/page_notice.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/core/discovery.dart';
import 'package:iptvmac/core/library_organizer.dart';
import 'package:iptvmac/core/models.dart';

import 'library_workspace.dart';
import 'play.dart';
import 'tv.dart';

class DiscoveryPanel extends StatefulWidget {
  const DiscoveryPanel({super.key, required this.data});
  final OrganizedLibrary data;
  @override
  State<DiscoveryPanel> createState() => _DiscoveryPanelState();
}

class _DiscoveryPanelState extends State<DiscoveryPanel> {
  final text = TextEditingController();
  Timer? debounce;
  String query = '', type = 'All', watch = 'Any', sort = 'Name';
  String? genre, category, country, seedKey;
  int? decade, minRuntime, runtime;
  double? rating;
  bool watchlist = false,
      favorites = false,
      because = false,
      hideDuplicates = false;
  String? previous;
  Object? cacheKey;
  OrganizedLibrary? cacheData;
  List<DiscoveryMatch> matches = [];

  @override
  void dispose() {
    debounce?.cancel();
    text.dispose();
    super.dispose();
  }

  List<LibraryTitle> get seeds =>
      (widget.data.titles
              .where((t) => t.started && t.lastWatched != null)
              .toList()
            ..sort((a, b) => b.lastWatched!.compareTo(a.lastWatched!)))
          .take(20)
          .toList();

  DiscoveryFilter get filter => DiscoveryFilter(
    text: query,
    type: type == 'Movies'
        ? ItemType.movie
        : type == 'Series'
        ? ItemType.series
        : null,
    genre: genre,
    category: category,
    minYear: decade,
    maxYear: decade == null ? null : decade! + 9,
    minRating: rating,
    minMinutes: minRuntime,
    maxMinutes: runtime,
    country: country,
    watched: watch,
    watchlistOnly: watchlist,
    favoritesOnly: favorites,
    hideDuplicates: hideDuplicates,
    sort: sort,
  );

  List<DiscoveryMatch> evaluate(
    LibraryModel model,
    List<LibraryTitle> history,
  ) {
    final seed =
        history.where((t) => t.key == seedKey).firstOrNull ??
        history.firstOrNull;
    if (because && seed == null) return [];
    final result = discover(
      EntertainmentStore(model.db.raw).personalized(widget.data.titles),
      filter,
      favorites: {
        for (final t in widget.data.titles)
          if (model.isFavorite(t.item)) t.key,
      },
      because: because ? seed : null,
    );
    if (sort == 'Personal priority') {
      final order = EntertainmentStore(model.db.raw)
          .personalized(result.map((m) => m.title));
      final rank = {for (final (i, t) in order.indexed) t.key: i};
      result.sort(
        (a, b) => (rank[a.title.key] ?? 0).compareTo(rank[b.title.key] ?? 0),
      );
    }
    return result;
  }

  void reset() {
    debounce?.cancel();
    text.clear();
    setState(() {
      query = '';
      type = 'All';
      watch = 'Any';
      sort = 'Name';
      genre = null;
      category = null;
      decade = null;
      minRuntime = null;
      runtime = null;
      rating = null;
      country = null;
      watchlist = false;
      favorites = false;
      hideDuplicates = false;
      because = false;
      seedKey = null;
    });
  }

  String _scope(LibraryModel model) =>
      model.allPlaylists ? 'all' : '${model.playlist?.id ?? 'all'}';

  void _applySavedFilter(Map<String, dynamic> entry) {
    debounce?.cancel();
    final raw = entry['filter'];
    if (raw is! Map) return;
    final restored = DiscoveryFilter.fromJson(Map<String, dynamic>.from(raw));
    text.text = restored.text;
    setState(() {
      query = restored.text;
      type = restored.type == ItemType.movie
          ? 'Movies'
          : restored.type == ItemType.series
          ? 'Series'
          : 'All';
      watch = restored.watched;
      sort = restored.sort;
      genre = restored.genre;
      category = restored.category;
      country = restored.country;
      decade = restored.minYear != null && restored.maxYear != null
          ? (restored.minYear! ~/ 10) * 10
          : null;
      minRuntime = restored.minMinutes;
      runtime = restored.maxMinutes;
      rating = restored.minRating;
      watchlist = restored.watchlistOnly;
      favorites = restored.favoritesOnly;
      hideDuplicates = restored.hideDuplicates;
      because = false;
      seedKey = null;
    });
  }

  Future<void> _saveCurrentFilter(LibraryModel model) async {
    debounce?.cancel();
    setState(() => query = text.text);
    final scope = _scope(model);
    final snapshot = filter.toJson();
    var draftName = '';
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Save discovery filter'),
        content: TextField(
          onChanged: (value) => draftName = value,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Filter name'),
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, draftName.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    try {
      await model.prefs.saveDiscoveryFilter(scope, {
        'id': DateTime.now().microsecondsSinceEpoch.toString(),
        'name': name.trim(),
        'filter': snapshot,
      });
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showPageNotice(
          const SnackBar(
            content: Text('Discovery filter saved on this device.'),
          ),
        );
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showPageNotice(
          SnackBar(content: Text('Could not save filter: $error')),
        );
    }
  }

  Future<void> _deleteSavedFilter(LibraryModel model, String id) async {
    await model.prefs.deleteDiscoveryFilter(_scope(model), id);
    if (mounted) setState(() {});
  }

  void _searchPerson(String value) {
    final term = value.trim();
    if (term.isEmpty) return;
    text.text = term;
    setState(() {
      query = term;
      because = false;
      seedKey = null;
    });
  }

  Future<void> pick(LibraryModel model) async {
    debounce?.cancel();
    setState(() => query = text.text);
    final pool = evaluate(model, seeds);
    var pick = surpriseMe(pool, previousKey: previous);
    if (pick == null) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Surprise Me'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pick!.title.item.name,
                    key: const Key('surprise-title'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    pick!.title.item.type == ItemType.series
                        ? 'Series'
                        : 'Movie',
                  ),
                  if (pick!.reason != null) Text(pick!.reason!),
                  const SizedBox(height: 12),
                  Text(
                    'Chosen from ${pool.length} matching titles. Pick Again selects another result; Play starts a movie or opens a series.',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
            TextButton(
              onPressed: pool.length < 2
                  ? null
                  : () => update(() {
                      previous = pick!.title.key;
                      pick = surpriseMe(pool, previousKey: previous);
                    }),
              child: const Text('Pick Again'),
            ),
            FilledButton.tonalIcon(
              onPressed: () {
                final item = pick!.title.item;
                previous = pick!.title.key;
                Navigator.pop(context);
                if (item.type == ItemType.movie) {
                  unawaited(playItem(this.context, item));
                } else {
                  unawaited(openItem(this.context, item));
                }
              },
              icon: const Icon(Icons.play_arrow),
              label: Text(
                pick!.title.item.type == ItemType.movie
                    ? 'Play'
                    : 'Open Series',
              ),
            ),
            FilledButton(
              onPressed: () {
                final item = pick!.title.item;
                previous = pick!.title.key;
                Navigator.pop(context);
                openItem(this.context, item);
              },
              child: const Text('Open Details'),
            ),
          ],
        ),
      ),
    );
    previous = pick?.title.key;
  }

  Widget choice<T>(
    String label,
    T value,
    List<(T, String)> choices,
    ValueChanged<T> change,
  ) => SizedBox(
    width: 190,
    child: DropdownButtonFormField<T>(
      key: ValueKey('$label-$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final c in choices)
          DropdownMenuItem(
            value: c.$1,
            child: Text(c.$2, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => setState(() => change(v as T)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>(), history = seeds;
    final genres = {
      for (final t in widget.data.titles) ...discoveryGenres(t),
    }.toList()..sort();
    final countries = <String, String>{};
    for (final title in widget.data.titles) {
      for (final value in (title.info?.country ?? '').split(
        RegExp(r'[,;/|]'),
      )) {
        final clean = value.trim();
        if (clean.isNotEmpty)
          countries.putIfAbsent(clean.toLowerCase(), () => clean);
      }
    }
    final savedFilters = model.prefs.savedDiscoveryFilters(_scope(model));
    final categories = <String, String>{};
    final names = {
      for (final c in Category.all(model.db.raw))
        '${c.accountId}:${c.type.name}:${c.remoteId}': c.name,
    };
    for (final t in widget.data.titles) {
      if (t.item.categoryId != null) {
        final k = discoveryCategory(t.item);
        categories[k] =
            '${names[k] ?? 'Provider category'} · ${t.item.type.name} · playlist ${t.item.accountId}';
      }
    }
    // Clear stale choices only when refreshed data no longer contains them.
    if (genre != null && !genres.contains(genre)) genre = null;
    if (category != null && !categories.containsKey(category)) category = null;
    if (country != null && !countries.containsKey(country)) country = null;
    final selected =
        history.where((t) => t.key == seedKey).firstOrNull ??
        history.firstOrNull;
    final key = (
      query,
      type,
      watch,
      sort,
      genre,
      category,
      decade,
      minRuntime,
      runtime,
      rating,
      country,
      watchlist,
      favorites,
      hideDuplicates,
      because,
      selected?.key,
    );
    if (!identical(cacheData, widget.data) || key != cacheKey) {
      cacheData = widget.data;
      cacheKey = key;
      matches = evaluate(model, history);
    }
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TvEditable(
                  builder: (_, node, readOnly, done) => TextField(
                    key: const Key('discovery-search'),
                    controller: text,
                    focusNode: node,
                    readOnly: readOnly,
                    decoration: const InputDecoration(
                      labelText: 'Title, actor or director',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onSubmitted: (_) {
                      debounce?.cancel();
                      setState(() => query = text.text);
                      done();
                    },
                    onChanged: (v) {
                      debounce?.cancel();
                      debounce = Timer(const Duration(milliseconds: 180), () {
                        if (mounted) setState(() => query = v);
                      });
                    },
                  ),
                ),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    choice('Type', type, [
                      ('All', 'Movies & Series'),
                      ('Movies', 'Movies'),
                      ('Series', 'Series'),
                    ], (v) => type = v),
                    choice('Sort', sort, [
                      ('Personal priority','Personal priority'),
                      for (final s in [
                        'Name',
                        'Rating',
                        'Newest year',
                        'Recently watched',
                        'Oldest year',
                        'Runtime shortest',
                        'Runtime longest',
                      ])
                        (s, s),
                    ], (v) => sort = v),
                    FilterChip(
                      label: const Text('Because You Watched'),
                      selected: because,
                      onSelected: (v) => setState(() => because = v),
                    ),
                    FilledButton.icon(
                      key: const Key('surprise-me'),
                      onPressed: matches.isEmpty ? null : () => pick(model),
                      icon: const Icon(Icons.shuffle),
                      label: const Text('Surprise Me'),
                    ),
                    TextButton(
                      onPressed: reset,
                      child: const Text('Reset Filters'),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Save filters'),
                      onPressed: () => _saveCurrentFilter(model),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Saved discovery filters',
                      onSelected: (value) {
                        if (value.startsWith('apply:')) {
                          final id = value.substring(6);
                          final entry = savedFilters
                              .where((f) => f['id'] == id)
                              .firstOrNull;
                          if (entry != null) _applySavedFilter(entry);
                        } else if (value.startsWith('delete:')) {
                          _deleteSavedFilter(model, value.substring(7));
                        }
                      },
                      itemBuilder: (_) => [
                        if (savedFilters.isEmpty)
                          const PopupMenuItem(
                            enabled: false,
                            child: Text('No saved filters yet'),
                          ),
                        for (final entry in savedFilters) ...[
                          PopupMenuItem(
                            value: 'apply:${entry['id']}',
                            child: Text('Apply: ${entry['name']}'),
                          ),
                          PopupMenuItem(
                            value: 'delete:${entry['id']}',
                            child: Text('Delete: ${entry['name']}'),
                          ),
                        ],
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.bookmarks_outlined),
                            const SizedBox(width: 6),
                            Text('Saved filters (${savedFilters.length})'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (because) ...[
                  if (selected != null)
                    choice<String>('Watched title', selected.key, [
                      for (final t in history) (t.key, t.item.name),
                    ], (v) => seedKey = v),
                  Text(
                    selected == null
                        ? 'Watch a title to build local recommendations. Manual watched marks alone do not create a viewing history.'
                        : 'Recommendations compare shared genres, cast, director and country using imported metadata. Watched titles are excluded; cross-playlist matches are included when those playlists are visible.',
                  ),
                ],
                ExpansionTile(
                  title: const Text('Advanced Filters'),
                  childrenPadding: const EdgeInsets.only(bottom: 12),
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        choice<String?>('Genre', genre, [
                          (null, 'All genres'),
                          for (final g in genres) (g, g),
                        ], (v) => genre = v),
                        choice<String?>('Provider category', category, [
                          (null, 'All categories'),
                          for (final e in categories.entries) (e.key, e.value),
                        ], (v) => category = v),
                        choice<String?>('Country', country, [
                          (null, 'Any country'),
                          for (final c
                              in countries.entries.toList()
                                ..sort((a, b) => a.value.compareTo(b.value)))
                            (c.key, c.value),
                        ], (v) => country = v),
                        choice<int?>('Release decade', decade, [
                          (null, 'Any year'),
                          for (final n in ({
                            for (final t in widget.data.titles)
                              if (t.year != null) (t.year! ~/ 10) * 10,
                          }.toList()..sort()).reversed)
                            (n, '${n}s'),
                        ], (v) => decade = v),
                        choice<double?>('Minimum rating', rating, [
                          (null, 'Any rating'),
                          (5, '5 / 10'),
                          (6, '6 / 10'),
                          (7, '7 / 10'),
                          (8, '8 / 10'),
                          (9, '9 / 10'),
                        ], (v) => rating = v),
                        choice<int?>('Minimum runtime', minRuntime, [
                          (null, 'Any minimum'),
                          (30, '30 minutes'),
                          (60, '60 minutes'),
                          (90, '90 minutes'),
                          (120, '120 minutes'),
                        ], (v) => minRuntime = v),
                        choice<int?>('Maximum runtime', runtime, [
                          (null, 'Any runtime'),
                          (30, '30 minutes'),
                          (60, '60 minutes'),
                          (90, '90 minutes'),
                          (120, '120 minutes'),
                          (180, '180 minutes'),
                        ], (v) => runtime = v),
                        FilterChip(
                          label: const Text('Hide duplicate titles'),
                          selected: hideDuplicates,
                          onSelected: (v) => setState(() => hideDuplicates = v),
                        ),
                        choice('Viewing status', watch, [
                          for (final s in [
                            'Any',
                            'Unwatched',
                            'In progress',
                            'Completed',
                          ])
                            (s, s),
                        ], (v) => watch = v),
                        FilterChip(
                          label: const Text('Watchlist Only'),
                          selected: watchlist,
                          onSelected: (v) => setState(() => watchlist = v),
                        ),
                        FilterChip(
                          label: const Text('Favorites Only'),
                          selected: favorites,
                          onSelected: (v) => setState(() => favorites = v),
                        ),
                      ],
                    ),
                  ],
                ),
                Text(
                  '${matches.length} matching titles · selected playlists and visible categories only',
                  key: const Key('discovery-count'),
                ),
                const Text(
                  'Filters use imported titles and cached metadata. Titles with unknown metadata are excluded when that metadata filter is active. No metadata download is triggered.',
                ),
                if (matches.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'No matching titles. Try Reset Filters or add viewing history for recommendations.',
                    ),
                  ),
              ],
            ),
          ),
        ),
        SliverList.builder(
          itemCount: matches.length,
          itemBuilder: (_, i) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (matches[i].reason != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                  child: Text(matches[i].reason!),
                ),
              LibraryTitleCard(title: matches[i].title, detailed: true),
              if (matches[i].availableCopies > 1)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'Available in ${matches[i].availableCopies} playlists',
                  ),
                ),
              if ((matches[i].title.info?.cast ?? '').trim().isNotEmpty ||
                  (matches[i].title.info?.director ?? '').trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Wrap(
                    spacing: 6,
                    children: [
                      for (final person
                          in (matches[i].title.info?.cast ?? '')
                              .split(RegExp(r'[,;|]'))
                              .map((v) => v.trim())
                              .where((v) => v.length > 1)
                              .take(4))
                        ActionChip(
                          label: Text('More with $person'),
                          onPressed: () => _searchPerson(person),
                        ),
                      if ((matches[i].title.info?.director ?? '')
                          .trim()
                          .isNotEmpty)
                        ActionChip(
                          label: Text(
                            'More by ${matches[i].title.info!.director}',
                          ),
                          onPressed: () =>
                              _searchPerson(matches[i].title.info!.director!),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
