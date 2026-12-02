import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/core/entertainment_evolution.dart';
import 'package:iptvmac/core/library_organizer.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/bstv/dashboard_model.dart';
import 'package:iptvmac/bstv/background_assets.dart';
import 'package:iptvmac/bstv/core_services.dart';

import 'tv.dart';
import 'play.dart';

/// One reusable, local workspace, embedded in Library and Unified Settings.
class EntertainmentStudio extends StatefulWidget {
  const EntertainmentStudio({super.key, this.initialTab = 'Collections', this.showTabs = true});
  final bool showTabs;
  final String initialTab;
  @override
  State<EntertainmentStudio> createState() => _EntertainmentStudioState();
}

class _EntertainmentStudioState extends State<EntertainmentStudio> {
  late String tab = widget.initialTab;
  String query = '';
  final selected = <String>{};
  String? groupId;
  DateTime day = DateTime.now();
  int? seededAccount;
  LibraryModel get model => context.read<LibraryModel>();
  EntertainmentStore get store => EntertainmentStore(model.db.raw);
  OrganizedLibrary? cachedLibrary;
  OrganizedLibrary? snapshotIdentity;
  OrganizedLibrary get library {
    final snapshot = model.organizedLibrary;
    if (cachedLibrary == null || !identical(snapshot, snapshotIdentity)) {
      snapshotIdentity = snapshot;
      cachedLibrary = model.db.read(
        (db) => OrganizedLibrary.read(
          db,
          accountId: model.allPlaylists ? null : model.account?.id,
        ),
      );
    }
    return cachedLibrary!;
  }

  void change(void Function(EntertainmentStore) action) {
    try {
      model.editLibrary((db) => action(EntertainmentStore(db)));
      model.scheduleSearch(immediate: true);
      setState(() {});
    } catch (e) {
      message(
        e is FormatException ? e.message : 'The change could not be saved.',
      );
    }
  }

  void message(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LibraryModel>();
    final account = model.account?.id;
    if (account != null && seededAccount != account) {
      seededAccount = account;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) change((s) => s.ensureSeasonal(account));
      });
    }
    return LayoutBuilder(
      builder: (context, bounds) => Column(
        children: [
          if (widget.showTabs) ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: bounds.maxHeight.isFinite
                  ? (bounds.maxHeight * .35).clamp(80.0, 180.0)
                  : 180,
            ),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final name in [
                      'Collections',
                      'Watchlists',
                      'Manage',
                      'Hidden',
                      'Versions',
                      'Franchises',
                      'Compare',
                      'Activity',
                      'Requests',
                      'Metadata & Ratings',
                    ])
                      ChoiceChip(
                        label: Text(name),
                        selected: tab == name,
                        onSelected: (_) => setState(() {
                          tab = name;
                          groupId = null;
                          query = '';
                        }),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: switch (tab) {
              'Collections' || 'Watchlists' => groups(),
              'Activity' => activity(),
              'Metadata & Ratings' => metadataSettings(),
              'Requests' => requests(),
              'Versions' => versions(),
              'Franchises' => franchises(),
              'Compare' => comparison(),
              _ => titles(),
            },
          ),
        ],
      ),
    );
  }

  Widget scroll(List<Widget> children) =>
      ListView(padding: const EdgeInsets.all(16), children: children);
  Widget input(
    String label,
    ValueChanged<String> changed, {
    String? value,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: TvEditable(
      builder: (_, node, readOnly, done) => TextFormField(
        key: ValueKey('evolution-field-$label'),
        initialValue: value,
        focusNode: node,
        readOnly: readOnly,
        onFieldSubmitted: (_) => done(),
        maxLines: lines,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        onChanged: changed,
      ),
    ),
  );
  Widget search() => input('Search titles', (v) => setState(() => query = v));
  Widget heading(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );
  Future<Map<String, String>?> fields(
    String title,
    Map<String, String> values,
  ) async {
    final result = Map<String, String>.from(values);
    String? error;
    return showDialog<Map<String, String>>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final e in values.entries)
                    input(e.key, (v) => result[e.key] = v, value: e.value),
                  if (error != null) Text(error!),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (result.values.any((v) => v.length > 8000)) {
                  set(() => error = 'Text is too long.');
                  return;
                }
                Navigator.pop(c, result);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> confirm(String title, String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> createGroup({String? season}) async {
    final account = model.account?.id;
    if (account == null) {
      message('Select a playlist first.');
      return;
    }
    if (season != null) {
      change((s) => s.addSeason(account, season));
      return;
    }
    final f = await fields(
      tab == 'Watchlists' ? 'Create named watchlist' : 'Create collection',
      {
        'Name': '',
        'Genres (comma separated)': '',
        'Keywords (comma separated)': '',
        'Minimum year': '',
        'Maximum year': '',
        'Minimum rating (0–10)': '',
        'Watched: Any, Watched or Unwatched': 'Any',
      },
    );
    if (f == null) return;
    try {
      final rule = SmartRule.fromJson({
        'genres': f['Genres (comma separated)'],
        'keywords': f['Keywords (comma separated)'],
        'minYear': f['Minimum year']!.isEmpty
            ? null
            : int.parse(f['Minimum year']!),
        'maxYear': f['Maximum year']!.isEmpty
            ? null
            : int.parse(f['Maximum year']!),
        'minRating': f['Minimum rating (0–10)']!.isEmpty
            ? null
            : double.parse(f['Minimum rating (0–10)']!),
        'watched': f['Watched: Any, Watched or Unwatched'],
      });
      final smart =
          rule.genres.isNotEmpty ||
          rule.keywords.isNotEmpty ||
          rule.minYear != null ||
          rule.maxYear != null ||
          rule.minRating != null ||
          rule.watched != 'Any';
      change(
        (s) => s.createGroup(
          account,
          f['Name']!,
          watchlist: tab == 'Watchlists',
          rule: smart ? rule.toJson() : null,
        ),
      );
    } catch (_) {
      message(
        'Enter valid years, a 0–10 rating and a supported watched state.',
      );
    }
  }

  Widget groups() {
    final data = library, s = store, watchlists = tab == 'Watchlists';
    final groups = s.sortedGroups(data, watchlists: watchlists);
    final active = groups.where((g) => g.id == groupId).firstOrNull;
    if (active != null) {
      final members = s.members(active, data);
      return scroll([
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton.icon(
              onPressed: () => setState(() => groupId = null),
              icon: const Icon(Icons.arrow_back),
              label: const Text('All groups'),
            ),
            TextButton(
              onPressed: () => rename(active),
              child: const Text('Rename'),
            ),
            TextButton(
              onPressed: () => configure(active),
              child: const Text('Rules & nesting'),
            ),
            TextButton(
              onPressed: () => exportGroup(active),
              child: const Text('Export collection'),
            ),
            TextButton(
              onPressed: () => addHome(active),
              child: const Text('Add Home row'),
            ),
            TextButton(
              onPressed: () async {
                if (await confirm(
                  'Delete ${active.name}?',
                  'Only this group is removed. Media, other groups and the default Watchlist are preserved.',
                ))
                  change((s) {
                    LibraryOrganizer.deleteCollection(s.db, active.id);
                    s.remove('group', active.id);
                    groupId = null;
                  });
              },
              child: const Text('Delete group'),
            ),
          ],
        ),
        heading(active.name),
        Text(
          '${members.length} available titles. Hidden and unavailable titles are not playable here.',
        ),
        if (s.get('group', active.id)['rule'] != null)
          const Text(
            'Smart rules update from the local library and cached metadata. Missing metadata does not match a required criterion.',
          ),
        for (final child in data.collections.where(
          (c) => s.get('group', c.id)['parent'] == active.id,
        ))
          ListTile(
            leading: const Icon(Icons.folder),
            title: Text(child.name),
            onTap: () => setState(() => groupId = child.id),
          ),
        for (final title in members.where((t) => !s.hidden(t.item)))
          ListTile(
            title: Text(s.title(title.item)),
            subtitle: Text('${title.item.type.name} · ${title.progressLabel}'),
            onTap: () => openItem(context, title.item),
            trailing: IconButton(
              tooltip: 'Remove from group',
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: s.get('group', active.id)['rule'] != null
                  ? null
                  : () => change(
                      (s) => LibraryOrganizer.removeMember(
                        s.db,
                        active.id,
                        title.item.type,
                        title.item.streamId,
                      ),
                    ),
            ),
          ),
        if (members.isEmpty)
          const Text(
            'No titles currently match. Add selected titles from Manage or adjust the rules.',
          ),
      ]);
    }
    return scroll([
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            onPressed: createGroup,
            icon: const Icon(Icons.add),
            label: Text(watchlists ? 'New watchlist' : 'New collection'),
          ),
          OutlinedButton(
            onPressed: importGroup,
            child: const Text('Import collection'),
          ),
          if (!watchlists)
            PopupMenuButton<String>(
              tooltip: 'Add seasonal collection',
              onSelected: (v) => createGroup(season: v),
              itemBuilder: (_) => [
                for (final name in EntertainmentStore.seasons.keys)
                  PopupMenuItem(value: name, child: Text(name)),
              ],
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Text('Add seasonal collection'),
              ),
            ),
        ],
      ),
      if (watchlists)
        const Padding(
          padding: EdgeInsets.all(12),
          child: Text(
            'The original Watchlist remains unchanged in Library → Watchlist. Named watchlists use independent membership.',
          ),
        ),
      for (final group in groups)
        Card(
          child: ListTile(
            title: Text(group.name),
            subtitle: Text(
              '${s.members(group, data).length} matching titles${s.get('group', group.id)['rule'] != null ? ' · Smart' : ''}',
            ),
            onTap: () => setState(() => groupId = group.id),
            trailing: Wrap(
              children: [
                IconButton(
                  tooltip: 'Move earlier',
                  icon: const Icon(Icons.arrow_upward),
                  onPressed: () => change((s) => s.moveGroup(group.id, -1)),
                ),
                IconButton(
                  tooltip: 'Move later',
                  icon: const Icon(Icons.arrow_downward),
                  onPressed: () => change((s) => s.moveGroup(group.id, 1)),
                ),
              ],
            ),
          ),
        ),
      if (groups.isEmpty)
        const Padding(
          padding: EdgeInsets.all(20),
          child: Text('No groups yet. Create one for the selected playlist.'),
        ),
    ]);
  }

  Future<void> rename(MediaCollection group) async {
    final f = await fields('Rename group', {
      'Name': group.name,
      'Description': group.description,
    });
    if (f != null)
      change(
        (s) => LibraryOrganizer.renameCollection(
          s.db,
          group.id,
          f['Name']!,
          f['Description']!,
        ),
      );
  }

  Future<void> configure(MediaCollection group) async {
    final config = store.get('group', group.id),
        r = Map<String, dynamic>.from(config['rule'] as Map? ?? {});
    final f = await fields('Collection rules & nesting', {
      'Genres (comma separated)': '${r['genres'] ?? ''}',
      'Keywords (comma separated)': '${r['keywords'] ?? ''}',
      'Minimum year': '${r['minYear'] ?? ''}',
      'Maximum year': '${r['maxYear'] ?? ''}',
      'Minimum rating': '${r['minRating'] ?? ''}',
      'Watched: Any, Watched or Unwatched': '${r['watched'] ?? 'Any'}',
      'Parent collection name (same playlist)':
          library.collections
              .where((c) => c.id == config['parent'])
              .firstOrNull
              ?.name ??
          '',
      'Start date MM-DD': '${config['start'] ?? ''}',
      'End date MM-DD': '${config['end'] ?? ''}',
      'Enabled: true or false': '${config['enabled'] ?? true}',
    });
    if (f == null) return;
    try {
      final nextRule = {
        'genres': f['Genres (comma separated)'],
        'keywords': f['Keywords (comma separated)'],
        'minYear': f['Minimum year']!.isEmpty
            ? null
            : int.parse(f['Minimum year']!),
        'maxYear': f['Maximum year']!.isEmpty
            ? null
            : int.parse(f['Maximum year']!),
        'minRating': f['Minimum rating']!.isEmpty
            ? null
            : double.parse(f['Minimum rating']!),
        'watched': f['Watched: Any, Watched or Unwatched'],
      };
      SmartRule.fromJson(nextRule);
      final start = f['Start date MM-DD']!, end = f['End date MM-DD']!;
      bool validDate(String value) {
        final date = DateTime.tryParse('2000-$value');
        return RegExp(r'^\d\d-\d\d$').hasMatch(value) &&
            date != null &&
            '${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}' ==
                value;
      }

      if ((start.isNotEmpty || end.isNotEmpty) &&
          (!validDate(start) || !validDate(end)))
        throw const FormatException(
          'Use valid MM-DD dates for both boundaries.',
        );
      final parentName = f['Parent collection name (same playlist)']!;
      final parents = library.collections
          .where(
            (c) =>
                c.accountId == group.accountId &&
                c.name == parentName &&
                c.id != group.id,
          )
          .toList();
      if (parentName.isNotEmpty && parents.length != 1)
        throw const FormatException('Choose a unique existing parent name.');
      final activeRule =
          nextRule['genres'] != '' ||
          nextRule['keywords'] != '' ||
          nextRule['minYear'] != null ||
          nextRule['maxYear'] != null ||
          nextRule['minRating'] != null ||
          nextRule['watched'] != 'Any';
      change(
        (s) => s.configureGroup(group.id, {
          ...config,
          'rule': activeRule ? nextRule : null,
          'parent': parentName.isEmpty ? '' : parents.single.id,
          'enabled': f['Enabled: true or false'] == 'true',
          if (start.isNotEmpty) 'start': start,
          if (end.isNotEmpty) 'end': end,
        }),
      );
    } catch (_) {
      message('Check dates, numeric rules and parent collection.');
    }
  }

  Future<void> exportGroup(MediaCollection group) async {
    try {
      await FilePicker.saveFile(
        fileName: 'collection.tvcollection',
        bytes: utf8.encode(store.exportCollection(group, library)),
        type: FileType.custom,
        allowedExtensions: ['tvcollection'],
      );
    } catch (_) {
      message('Collection export did not finish.');
    }
  }

  Future<void> importGroup() async {
    try {
      final account = model.account?.id;
      if (account == null) {
        message('Select a playlist first.');
        return;
      }
      final file = await FilePicker.pickFile(type: FileType.any);
      if (file == null) return;
      if ((await file.length() ?? 0) > 262144)
        throw const FormatException('File too large.');
      final text = utf8.decode(await file.readAsBytes());
      change((s) => s.importCollection(text, account, library));
    } catch (_) {
      message('Unsupported or invalid collection. Your library was preserved.');
    }
  }

  Future<void> addHome(MediaCollection group) async {
    try {
      var theme = model.prefs.bstvTheme;
      for (final device in DashboardDevice.values) {
        final layout = theme.layoutFor(device);
        final bottom = layout.widgets.fold<double>(
          0,
          (v, w) => v > w.y + w.height ? v : w.y + w.height,
        );
        final row = DashboardInstance(
          id: 'collection-${DateTime.now().microsecondsSinceEpoch}',
          kind: DashboardKind.movies,
          title: group.name.length > 80
              ? group.name.substring(0, 80)
              : group.name,
          sort: 'collection',
          categoryId: group.id,
          x: 0,
          y: bottom + 16,
          width: layout.canvasWidth,
          height: 320,
          displayStyle: 'carousel',
        );
        theme = theme.withLayout(
          DashboardLayout(device: device, widgets: [...layout.widgets, row]),
        );
      }
      await model.applyBstvTheme(
        theme.withInterface(theme.interface.copyWith(homeRows: true)),
      );
      message(
        'Collection row added to each device layout. Edit it in Dashboard customization.',
      );
    } catch (_) {
      message('The Home row could not be saved.');
    }
  }

  Widget titles() {
    final data = library, s = store;
    final visible = data.titles
        .where(
          (t) =>
              (tab == 'Hidden' ? s.hidden(t.item) : !s.hidden(t.item)) &&
              s.title(t.item).toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: search(),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Text('${selected.length} selected'),
              TextButton(
                onPressed: () =>
                    setState(() => selected.addAll(visible.map((t) => t.key))),
                child: const Text('Select matching'),
              ),
              TextButton(
                onPressed: () => setState(selected.clear),
                child: const Text('Clear selection'),
              ),
              PopupMenuButton<String>(
                tooltip: 'Bulk actions',
                onSelected: bulk,
                itemBuilder: (_) => [
                  for (final action in [
                    'Add to group',
                    'Favorite',
                    'Hide',
                    'Restore',
                    'Mark watched',
                    'Mark unwatched',
                    'Exclude recommendations',
                    'Include recommendations',
                  ])
                    PopupMenuItem(value: action, child: Text(action)),
                ],
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('Bulk actions'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: visible.length,
            padding: const EdgeInsets.all(12),
            itemBuilder: (_, i) {
              final t = visible[i];
              return Card(
                child: ListTile(
                  leading: Checkbox(
                    value: selected.contains(t.key),
                    onChanged: (v) => setState(
                      () => v == true
                          ? selected.add(t.key)
                          : selected.remove(t.key),
                    ),
                  ),
                  title: Text(s.title(t.item)),
                  subtitle: Text(
                    '${model.accountById(t.item.accountId)?.name ?? 'Playlist'} · ${t.item.type.name} · ${t.year ?? 'Year unknown'} · ${s.get('title', t.key)['priority'] ?? 'Normal'}',
                  ),
                  onTap: () => editTitle(t),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) =>
                        change((s) => s.flag(t.item, 'priority', v)),
                    itemBuilder: (_) => [
                      for (final p in [
                        'High Priority',
                        'Watch Soon',
                        'Watch Later',
                        'Not Interested',
                        'Normal',
                      ])
                        PopupMenuItem(value: p, child: Text(p)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> bulk(String action) async {
    final titles = library.titles
        .where((t) => selected.contains(t.key))
        .toList();
    if (titles.isEmpty) {
      message('Select titles first.');
      return;
    }
    if (action == 'Add to group') {
      final groups = library.collections
          .where(
            (g) =>
                titles.every((t) => t.item.accountId == g.accountId) &&
                store.get('group', g.id)['rule'] == null,
          )
          .toList();
      final id = await showDialog<String>(
        context: context,
        builder: (c) => SimpleDialog(
          title: const Text('Choose collection or watchlist'),
          children: [
            for (final g in groups)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(c, g.id),
                child: Text(g.name),
              ),
            if (groups.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Create a manual group first. All selected titles must belong to its playlist.',
                ),
              ),
          ],
        ),
      );
      if (id != null)
        change((s) {
          for (final t in titles) {
            LibraryOrganizer.addToCollection(s.db, id, t.item);
          }
        });
      return;
    }
    if (!await confirm(
      '$action ${titles.length} titles?',
      'This changes only your local library preferences. Provider content and files are preserved.',
    ))
      return;
    if (action == 'Favorite') {
      for (final t in titles) {
        if (!model.isFavorite(t.item)) await model.toggleFavorite(t.item);
      }
      return;
    }
    change((s) {
      for (final t in titles) {
        switch (action) {
          case 'Hide':
            s.flag(t.item, 'hidden', true);
          case 'Restore':
            s.flag(t.item, 'hidden', false);
          case 'Exclude recommendations':
            s.flag(t.item, 'excluded', true);
          case 'Include recommendations':
            s.flag(t.item, 'excluded', false);
          case 'Mark watched':
            s.put(
              'title',
              t.key,
              s.get('title', t.key)..['watchedOverride'] = true,
            );
            LibraryOrganizer.markWatched(s.db, t.item);
          case 'Mark unwatched':
            s.put(
              'title',
              t.key,
              s.get('title', t.key)..['watchedOverride'] = false,
            );
        }
      }
    });
  }

  Future<void> editTitle(LibraryTitle title) async {
    final info = store.effectiveInfo(title.item, title.info);
    final f = await fields('Local metadata — provider data is preserved', {
      'Title': info.title ?? title.item.name,
      'Description': info.plot ?? '',
      'Genres': info.genre ?? '',
      'Cast': info.cast ?? '',
      'Director': info.director ?? '',
      'Year': '${info.year ?? ''}',
      'Runtime minutes': '${info.durationMinutes ?? ''}',
      'Poster URL': info.posterURL?.toString() ?? '',
      'Background URL': info.backdropURL?.toString() ?? '',
    });
    if (f == null) return;
    try {
      final fields = <String, dynamic>{
        'title': f['Title'],
        'plot': f['Description'],
        'genre': f['Genres'],
        'cast': f['Cast'],
        'director': f['Director'],
        if (f['Year']!.isNotEmpty) 'year': int.parse(f['Year']!),
        if (f['Runtime minutes']!.isNotEmpty)
          'durationMinutes': int.parse(f['Runtime minutes']!),
        if (f['Poster URL']!.isNotEmpty) 'posterURL': f['Poster URL'],
        if (f['Background URL']!.isNotEmpty) 'backdropURL': f['Background URL'],
      };
      change((s) => s.overrideInfo(title.item, fields));
    } catch (_) {
      message('Invalid metadata. Enter a valid year, runtime and artwork URL.');
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Artwork & metadata'),
        children: [
          SimpleDialogOption(
            onPressed: () {
              Navigator.pop(c);
              importArtwork(title.item);
            },
            child: const Text('Import local poster (JPG, PNG, WebP)'),
          ),
          SimpleDialogOption(
            onPressed: () {
              Navigator.pop(c);
              importArtwork(title.item, slot: 'backdropAsset');
            },
            child: const Text('Import local background'),
          ),
          SimpleDialogOption(
            onPressed: () {
              Navigator.pop(c);
              importArtwork(title.item, slot: 'thumbnailAsset');
            },
            child: const Text('Import local landscape thumbnail'),
          ),
          SimpleDialogOption(
            onPressed: () {
              Navigator.pop(c);
              change((s) {
                s.remove('metadata', title.key);
                final flags = s.get('title', title.key)
                  ..remove('posterAsset')
                  ..remove('backdropAsset')
                  ..remove('thumbnailAsset');
                s.put('title', title.key, flags);
              });
            },
            child: const Text('Restore provider metadata and artwork'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(c),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> importArtwork(Item item, {String slot = 'posterAsset'}) async {
    try {
      final file = await FilePicker.pickFile(type: FileType.image);
      if (file == null) return;
      if ((await file.length() ?? 0) > BackgroundAssets.maxBytes)
        throw const FormatException('Image too large.');
      final bytes = await file.readAsBytes();
      final id = await BackgroundAssets.validate(bytes);
      if (!mounted) return;
      await context.read<CoreServices>().backgroundAssets.install({id: bytes});
      change(
        (s) => s.put(
          'title',
          libraryKey(item),
          s.get('title', libraryKey(item))..[slot] = id,
        ),
      );
    } catch (_) {
      message('Image rejected. Use a valid bounded JPG, PNG or WebP image.');
    }
  }

  Widget franchises() {
    final data = library;
    return scroll([
      const Text(
        'Only complete installment lists explicitly supplied in cached provider metadata can establish missing titles. Suggestions alone are not proof.',
      ),
      for (final group in data.franchises)
        ExpansionTile(
          title: Text(group.name),
          children: [
            for (final expected in {
              for (final t in group.titles)
                for (final entry
                    in t.info?.collectionTitles ?? <Map<String, dynamic>>[])
                  '${entry['title']}:${entry['year']}': entry,
            }.values)
              Builder(
                builder: (context) {
                  final matches = data.titles
                      .where(
                        (t) =>
                            t.item.name.toLowerCase() ==
                                (expected['title'] as String).toLowerCase() &&
                            (expected['year'] == null ||
                                t.year == expected['year']),
                      )
                      .toList();
                  return ListTile(
                    title: Text(
                      '${expected['title']} (${expected['year'] ?? 'Year unknown'})',
                    ),
                    subtitle: Text(
                      matches.isEmpty
                          ? 'Unavailable in the selected library — cannot play'
                          : 'Available in your library',
                    ),
                    onTap: matches.isEmpty
                        ? null
                        : () => openItem(context, matches.first.item),
                  );
                },
              ),
            if (!group.titles.any(
              (t) => t.info?.collectionTitles.isNotEmpty == true,
            ))
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'No complete installment manifest is cached. Missing titles are unknown.',
                ),
              ),
          ],
        ),
      if (data.franchises.isEmpty)
        const Text('No franchise associations are cached yet.'),
    ]);
  }

  Widget versions() {
    final groups = store.duplicateVersions(
      library.titles.where((t) => !store.hidden(t.item)),
    );
    return scroll([
      const Text(
        'Potential versions require the same normalized title, media type and known release year. Review the provider before playing.',
      ),
      for (final group in groups.values)
        ExpansionTile(
          title: Text('${group.first.item.name} (${group.first.year})'),
          children: [
            for (final t in group)
              ListTile(
                title: Text(t.item.name),
                subtitle: Text(
                  '${model.accountById(t.item.accountId)?.name ?? 'Playlist'} · ${t.item.containerExt ?? 'Format unknown'}',
                ),
                onTap: () => openItem(context, t.item, chooseVersion: false),
              ),
          ],
        ),
      if (groups.isEmpty)
        const Padding(
          padding: EdgeInsets.all(20),
          child: Text('No confidently matched versions in cached metadata.'),
        ),
    ]);
  }

  Widget comparison() {
    final titles = library.titles
        .where((t) => selected.contains(t.key))
        .take(6)
        .toList();
    return scroll([
      const Text(
        'Select up to six titles in Manage to compare. Provider ratings use a 0–10 scale; missing data stays unknown.',
      ),
      for (final t in titles)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(store.title(t.item)),
                Text(
                  'Year: ${t.year ?? 'Unknown'} · Rating: ${t.rating ?? 'Unknown'}/10',
                ),
                Text(
                  'Runtime: ${t.info?.durationMinutes ?? 'Unknown'} minutes',
                ),
                Text('Genres: ${t.info?.genre ?? 'Unknown'}'),
                Text('Director: ${t.info?.director ?? 'Unknown'}'),
                Text('Container: ${t.item.containerExt ?? 'Unknown'}'),
                Text(
                  'Resolution, codec, audio and subtitle tracks: available only after stream inspection; not inferred from filenames.',
                ),
              ],
            ),
          ),
        ),
    ]);
  }

  Widget activity() {
    final data = library,
        history = model.db.raw.select(
          "SELECT updated,type,position,duration FROM history WHERE (? IS NULL OR accountId=?)",
          [
            model.allPlaylists ? null : model.account?.id,
            model.allPlaylists ? null : model.account?.id,
          ],
        );
    final month = history
        .where(
          (r) => '${r['updated']}'.startsWith(
            '${day.year}-${day.month.toString().padLeft(2, '0')}',
          ),
        )
        .length;
    final date =
        '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    final events = store.activity(
      accountId: model.allPlaylists ? null : model.account?.id,
    );
    double hours(bool Function(Map<String, dynamic>) include) =>
        events
            .where(include)
            .fold<double>(0, (n, e) => n + (e['seconds'] as num).toDouble()) /
        3600;
    final weekStart = DateTime(
      day.year,
      day.month,
      day.day,
    ).subtract(Duration(days: day.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 7));
    return scroll([
      heading('Local activity'),
      Text(
        'Selected day: ${hours((e) => e['day'] == date).toStringAsFixed(2)} h · Week: ${hours((e) {
          final d = DateTime.parse(e['day'] as String);
          return !d.isBefore(weekStart) && d.isBefore(weekEnd);
        }).toStringAsFixed(2)} h · Month: ${hours((e) => (e['day'] as String).startsWith(date.substring(0, 7))).toStringAsFixed(2)} h · Year: ${hours((e) => (e['day'] as String).startsWith('${day.year}-')).toStringAsFixed(2)} h',
      ),
      OutlinedButton(
        onPressed: () async {
          if (await confirm(
            'Clear local statistics?',
            'Recorded timing intervals for the selected playlist scope will be removed. Resume points, viewing history, favorites and media are preserved.',
          ))
            change((st) {
              for (final e in st.all('activity').entries) {
                if (model.allPlaylists ||
                    (e.value['key'] as String).startsWith(
                      '${model.account?.id}:',
                    ))
                  st.remove('activity', e.key);
              }
            });
        },
        child: const Text('Clear recorded statistics (keep history)'),
      ),

      Text(
        '${hours((_) => true).toStringAsFixed(2)} hours recorded for the selected playlist scope since local statistics were enabled. Estimated from bounded playback progress intervals; seeking, pausing and the first interval can reduce accuracy.',
      ),
      Text(
        '${data.titles.where((t) => t.completed && t.item.type == ItemType.movie).length} completed movies · ${data.titles.fold<int>(0, (n, t) => n + t.watchedEpisodes)} completed cached episodes',
      ),
      const Text(
        'Resume history records the latest playback point, not total viewing duration or every viewing session. Total viewing time is not fabricated.',
      ),
      CalendarDatePicker(
        initialDate: day,
        firstDate: DateTime(2000),
        lastDate: DateTime(DateTime.now().year + 1),
        onDateChanged: (v) => setState(() => day = v),
      ),
      Text(
        '${history.where((r) => '${r['updated']}'.startsWith(date)).length} latest resume updates on $date · $month in this month',
      ),
      for (final t in data.titles.where(
        (t) =>
            t.lastWatched != null &&
            '${t.lastWatched!.year}-${t.lastWatched!.month.toString().padLeft(2, '0')}-${t.lastWatched!.day.toString().padLeft(2, '0')}' ==
                date,
      ))
        ListTile(
          title: Text(store.title(t.item)),
          subtitle: Text(t.progressLabel),
          onTap: () => openItem(context, t.item),
        ),
    ]);
  }

  Widget requests() {
    final s = store, available = s.availableRequests(library).toSet();
    return scroll([
      SwitchListTile(
        title: const Text('Requested-title availability notices'),
        subtitle: const Text(
          'Local library matches only; no acquisition or external requests.',
        ),
        value: s.settings['notifications'] == true,
        onChanged: (v) => change((s) => s.setting('notifications', v)),
      ),
      FilledButton(
        onPressed: () async {
          final f = await fields('Track a requested title', {
            'Exact title': '',
          });
          if (f != null) change((s) => s.requestTitle(f['Exact title']!));
        },
        child: const Text('Track title'),
      ),
      for (final entry in s.all('request').entries)
        ListTile(
          title: Text('${entry.value['title']}'),
          subtitle: Text(
            available.contains(entry.key)
                ? 'Available in your current library'
                : 'Not available / notices disabled',
          ),
          trailing: IconButton(
            tooltip: 'Stop tracking',
            icon: const Icon(Icons.close),
            onPressed: () => change((s) => s.remove('request', entry.key)),
          ),
        ),
    ]);
  }

  Widget metadataSettings() {
    final s = store.settings;
    Widget toggle(String key, String label) => SwitchListTile(
      title: Text(label),
      value: s[key] == true,
      onChanged: (v) => change((st) => st.setting(key, v)),
    );
    Widget provider(String key, String label) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: DropdownButtonFormField<String>(
        initialValue: s[key] as String,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final p in EntertainmentStore.providers)
            DropdownMenuItem(value: p, child: Text(p)),
        ],
        onChanged: (v) {
          if (v != null) change((st) => st.setting(key, v));
        },
      ),
    );
    return scroll([
      heading('Metadata & Ratings'),
      const Text(
        'Everything below is stored locally. External providers remain unavailable until an authorized adapter is supplied. Selecting one never transmits credentials or starts a connection.',
      ),
      provider('metadataProvider', 'Metadata provider'),
      provider('ratingProvider', 'Rating provider'),
      Text(EntertainmentStore.providerStatus(s['metadataProvider'] as String)),
      const Text(
        'Rating sources use scores explicitly supplied in IPTV metadata. Badges show original scales; filtering uses equivalent 0–10 scores. No direct external service connection is implied.',
      ),
      OutlinedButton(
        onPressed: () async {
          final provider = s['metadataProvider'] as String;
          if (provider != 'Automatic' && provider != 'IPTV provider') {
            message(EntertainmentStore.providerStatus(provider));
            return;
          }
          if (s['offline'] == true) {
            message(
              'Offline metadata is enabled; no connection was attempted.',
            );
            return;
          }
          final item = model.organizedLibrary.titles
              .map((t) => t.item)
              .where(model.hasInfo)
              .firstOrNull;
          if (item == null) {
            message(
              'No compatible IPTV movie or series is available for a metadata test.',
            );
            return;
          }
          try {
            final info = await model.testMetadataConnection(item);
            message(
              info.hasContent
                  ? 'IPTV metadata request completed.'
                  : 'IPTV metadata returned no usable information.',
            );
          } catch (_) {
            message(
              'Metadata request failed. Playback and saved data are unchanged.',
            );
          }
        },
        child: const Text('Test selected metadata provider'),
      ),
      TextButton(
        onPressed: () async {
          final f = await fields('Rating fallback priority', {
            'Providers, in order (comma separated)':
                s['providerPriority'] as String,
          });
          if (f != null)
            change(
              (st) => st.setting(
                'providerPriority',
                f['Providers, in order (comma separated)'],
              ),
            );
        },
        child: const Text('Reorder rating source priority'),
      ),
      toggle('fallback', 'Fall back to available IPTV metadata'),
      toggle('offline', 'Offline metadata: cached data only'),
      toggle(
        'refresh',
        'Refresh expired provider metadata when opening details',
      ),
      toggle('posterRatings', 'Show ratings on posters'),
      toggle('detailRatings', 'Show ratings in details'),
      toggle('movieRatings', 'Movie ratings'),
      toggle('seriesRatings', 'Series ratings'),
      toggle('multipleRatings', 'Show multiple ratings when available'),
      toggle('statistics', 'Record local viewing time from future playback'),
      SwitchListTile(
        title: const Text('Group matching versions in catalog and search'),
        subtitle: const Text('Optional. Keeps every provider stream and offers a version chooser. Favorites and resume history are not grouped.'),
        value: s['groupVersions'] == true,
        onChanged: (value) {
          change((st) => st.setting('groupVersions', value));
          model.scheduleSearch(immediate: true);
        },
      ),
      toggle('smart', 'Evaluate smart collection rules'),
      toggle('seasonal', 'Enable seasonal collections'),
      DropdownButtonFormField<String>(
        initialValue: s['badgePosition'] as String,
        decoration: const InputDecoration(labelText: 'Rating badge position'),
        items: [
          for (final value in [
            'topLeft',
            'topRight',
            'bottomLeft',
            'bottomRight',
          ])
            DropdownMenuItem(value: value, child: Text(value)),
        ],
        onChanged: (v) {
          if (v != null) change((st) => st.setting('badgePosition', v));
        },
      ),
      Text('Badge size: ${(s['badgeSize'] as num).round()}'),
      Slider(
        value: (s['badgeSize'] as num).toDouble(),
        min: 10,
        max: 28,
        divisions: 18,
        onChanged: (v) => change((st) => st.setting('badgeSize', v)),
      ),
      Text('Badge opacity: ${((s['badgeOpacity'] as num) * 100).round()}%'),
      Slider(
        value: (s['badgeOpacity'] as num).toDouble(),
        min: .2,
        max: 1,
        divisions: 8,
        onChanged: (v) => change((st) => st.setting('badgeOpacity', v)),
      ),
      TextButton(
        onPressed: () async {
          final f = await fields('Badge colors', {
            'Background ARGB (8 hex digits)': (s['badgeBackground'] as int)
                .toRadixString(16),
            'Text ARGB (8 hex digits)': (s['badgeText'] as int).toRadixString(
              16,
            ),
          });
          if (f != null) {
            try {
              final bg = int.parse(
                    f['Background ARGB (8 hex digits)']!,
                    radix: 16,
                  ),
                  fg = int.parse(f['Text ARGB (8 hex digits)']!, radix: 16);
              if (bg < 0 || bg > 0xffffffff || fg < 0 || fg > 0xffffffff)
                throw const FormatException();
              change((st) {
                st.setting('badgeBackground', bg);
                st.setting('badgeText', fg);
              });
            } catch (_) {
              message('Use eight hexadecimal ARGB digits.');
            }
          }
        },
        child: const Text('Customize badge colors'),
      ),
      for (final entry in {
        'preferredGenres': 'Favorite genres',
        'excludedGenres': 'Excluded genres',
        'excludedPeople': 'Excluded actors/directors',
        'excludedKeywords': 'Excluded title/plot keywords',
      }.entries)
        input(
          '${entry.value} (comma separated)',
          (v) => change((st) => st.setting(entry.key, v)),
          value: s[entry.key] as String,
        ),
      heading('Content information sections'),
      for (final section in EntertainmentStore.words(
        s['detailOrder'] as String,
      ))
        ListTile(
          title: Text(section),
          leading: Checkbox(
            value: !EntertainmentStore.words(s['hiddenDetails'] as String)
                .contains(section),
            onChanged: (v) => change((st) {
              final hidden = EntertainmentStore.words(
                st.settings['hiddenDetails'] as String,
              );
              if (v == true) {
                hidden.remove(section);
              } else {
                hidden.add(section);
              }
              st.setting('hiddenDetails', hidden.join(','));
            }),
          ),
          trailing: Wrap(
            children: [
              IconButton(
                tooltip: 'Move section earlier',
                icon: const Icon(Icons.arrow_upward),
                onPressed: () => change((st) {
                  final order = EntertainmentStore.words(
                        st.settings['detailOrder'] as String,
                      ),
                      index = order.indexOf(section);
                  if (index > 0) {
                    order.removeAt(index);
                    order.insert(index - 1, section);
                    st.setting('detailOrder', order.join(','));
                  }
                }),
              ),
              IconButton(
                tooltip: 'Move section later',
                icon: const Icon(Icons.arrow_downward),
                onPressed: () => change((st) {
                  final order = EntertainmentStore.words(
                        st.settings['detailOrder'] as String,
                      ),
                      index = order.indexOf(section);
                  if (index < order.length - 1) {
                    order.removeAt(index);
                    order.insert(index + 1, section);
                    st.setting('detailOrder', order.join(','));
                  }
                }),
              ),
            ],
          ),
        ),
      const Text(
        'IPTV metadata uses the existing local cache. Critic/audience scores and other providers are never invented. Manual overrides win until explicitly restored.',
      ),
      OutlinedButton(
        onPressed: () async {
          if (await confirm(
            'Clear metadata cache?',
            'Only downloaded metadata is removed. Accounts, local overrides and playback history are preserved.',
          ))
            change((s) => s.db.execute('DELETE FROM item_info'));
        },
        child: const Text('Clear downloaded metadata cache'),
      ),
    ]);
  }
}

class EntertainmentRatingBadge extends StatelessWidget {
  const EntertainmentRatingBadge({
    super.key,
    required this.item,
    required this.child,
  });
  final Item item;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final m = context.watch<LibraryModel>(),
        s = EntertainmentStore(m.db.raw),
        prefs = s.settings;
    final rating = s.ratings(item, m.cachedInfo(item)).firstOrNull;
    final value = rating?.normalized;
    if (value == null || prefs['posterRatings'] != true) return child;
    final pos = prefs['badgePosition'] as String;
    return Stack(
      children: [
        child,
        Positioned(
          top: pos.startsWith('top') ? 6 : null,
          bottom: pos.startsWith('bottom') ? 6 : null,
          left: pos.endsWith('Left') ? 6 : null,
          right: pos.endsWith('Right') ? 6 : null,
          child: Tooltip(
            message:
                '${rating!.label}: ${rating.display}. Supplied in IPTV metadata.',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
              decoration: BoxDecoration(
                color: Color(
                  prefs['badgeBackground'] as int,
                ).withValues(alpha: (prefs['badgeOpacity'] as num).toDouble()),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                '★ ${rating.display}',
                style: TextStyle(
                  fontSize: (prefs['badgeSize'] as num).toDouble(),
                  color: Color(prefs['badgeText'] as int),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
