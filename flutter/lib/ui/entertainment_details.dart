import 'tv.dart';

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/bstv/core_services.dart';
import 'package:iptvmac/core/entertainment_evolution.dart';
import 'package:iptvmac/core/library_organizer.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/core/item_info.dart';

import 'entertainment_studio.dart';
import 'play.dart';

class EntertainmentPoster extends StatelessWidget {
  const EntertainmentPoster({
    super.key,
    required this.item,
    required this.child,
    this.slot = 'posterAsset',
    this.aspectRatio = 2 / 3,
  });
  final Item item;
  final Widget child;
  final String slot;
  final double aspectRatio;
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>(),
        store = EntertainmentStore(model.db.raw);
    final asset =
        (store.get('title', libraryKey(item))[slot] ??
                store.get('title', libraryKey(item))['posterAsset'])
            as String?;
    final poster = asset == null
        ? child
        : FutureBuilder<Uint8List?>(
            future: context.read<CoreServices>().backgroundAssets.read(asset),
            builder: (_, snapshot) => snapshot.data == null
                ? child
                : AspectRatio(
                    aspectRatio: aspectRatio,
                    child: Image.memory(
                      snapshot.data!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, error, stack) => child,
                    ),
                  ),
          );
    return EntertainmentRatingBadge(item: item, child: poster);
  }
}

class EntertainmentDetails extends StatelessWidget {
  const EntertainmentDetails({super.key, required this.item});
  final Item item;
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>(),
        store = EntertainmentStore(model.db.raw),
        info = model.cachedInfo(item),
        settings = store.settings;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (settings['detailRatings'] == true)
                for (final rating in store.ratings(item, info))
                  Tooltip(
                    message:
                        'Supplied by IPTV metadata; original scale retained.',
                    child: Chip(
                      label: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: (MediaQuery.sizeOf(context).width - 100)
                              .clamp(100, 500),
                        ),
                        child: Wrap(
                          spacing: 4,
                          children: [
                            Text(
                              rating.value.toStringAsFixed(
                                rating.value == rating.value.roundToDouble()
                                    ? 0
                                    : 1,
                              ),
                            ),
                            Text('/ ${rating.scale.toInt()} · ${rating.label}'),
                          ],
                        ),
                      ),
                    ),
                  ),
            ],
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Metadata & title tools'),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('Metadata sources & conflicts'),
                        content: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('IPTV provider cache (original)'),
                              Text(
                                _describe(
                                  ItemInfoStore.cached(
                                        model.db.raw,
                                        accountId: item.accountId,
                                        type: item.type,
                                        streamId: item.streamId,
                                        maxAge: null,
                                      )?.toJson() ??
                                      {},
                                ),
                              ),
                              const Divider(),
                              const Text('Local overrides (take precedence)'),
                              Text(
                                _describe(
                                  store.get('metadata', libraryKey(item)),
                                ),
                              ),
                              const Text(
                                'External title matching is unavailable until an authorized provider adapter is configured.',
                              ),
                            ],
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c),
                            child: const Text('Keep local changes'),
                          ),
                          TextButton(
                            onPressed: () {
                              model.editLibrary(
                                (db) =>
                                    EntertainmentStore(db)
                                        .remove('metadata', libraryKey(item)),
                              );
                              Navigator.pop(c);
                            },
                            child: const Text('Use provider metadata'),
                          ),
                        ],
                      ),
                    ),
                    child: const Text('Metadata sources'),
                  ),
                  TextButton(
                    onPressed: () => _match(context, model),
                    child: const Text('Correct cached title match'),
                  ),
                  TextButton(
                    onPressed: () => _people(context, model, info),
                    child: const Text('Cast & director titles'),
                  ),
                  TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('Technical information'),
                        content: Text(
                          'Container: ${item.containerExt ?? 'Unknown'}\n${info?.technical.entries.map((e) => '${e.key}: ${e.key.endsWith('URL') ? 'Image reference (hidden)' : e.value}').join('\n') ?? ''}\nProvider-supplied technical facts are shown only when present. Missing fields require playback inspection; nothing is inferred from the title.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c),
                            child: const Text('Close'),
                          ),
                        ],
                      ),
                    ),
                    child: const Text('Technical info'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => Scaffold(
                          appBar: AppBar(
                            title: const Text('Local title management'),
                          ),
                          body: const EntertainmentStudio(initialTab: 'Manage'),
                        ),
                      ),
                    ),
                    child: const Text('Manage local metadata'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _match(BuildContext context, LibraryModel model) async {
    final query = TextEditingController();
    final candidate = await showDialog<LibraryTitle>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) {
          final titles = model.allOrganizedLibrary.titles
              .where(
                (t) =>
                    t.info?.hasContent == true &&
                    t.item.name.toLowerCase().contains(
                      query.text.toLowerCase(),
                    ),
              )
              .take(100)
              .toList();
          return AlertDialog(
            title: const Text('Use metadata from a cached library title'),
            content: SizedBox(
              width: 500,
              height: 400,
              child: Column(
                children: [
                  TvEditable(
                    builder: (_, node, readOnly, done) => TextField(
                      focusNode: node,
                      readOnly: readOnly,
                      onSubmitted: (_) => done(),
                      controller: query,
                      decoration: const InputDecoration(
                        labelText: 'Search cached titles',
                      ),
                      onChanged: (_) => update(() {}),
                    ),
                  ),
                  const Text(
                    'Changes metadata only. Playback still uses the original title’s stream.',
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: titles.length,
                      itemBuilder: (_, i) => ListTile(
                        title: Text(titles[i].item.name),
                        subtitle: Text('${titles[i].year ?? 'Year unknown'}'),
                        onTap: () => Navigator.pop(c, titles[i]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('Cancel'),
              ),
            ],
          );
        },
      ),
    );
    query.dispose();
    if (candidate == null || !context.mounted) return;
    final fields = Map<String, dynamic>.from(candidate.info!.toJson())
      ..removeWhere(
        (key, value) => !{
          'title',
          'plot',
          'genre',
          'cast',
          'director',
          'year',
          'durationMinutes',
          'posterURL',
          'backdropURL',
        }.contains(key),
      );
    fields['title'] = candidate.info!.title ?? candidate.item.name;
    try {
      model.editLibrary(
        (db) => EntertainmentStore(db).overrideInfo(item, fields),
      );
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cached metadata could not be applied. Original data is preserved.',
            ),
          ),
        );
    }
  }

  static String _describe(Map<String, dynamic> values) => values.isEmpty
      ? 'None available'
      : values.entries
            .map(
              (e) =>
                  '${e.key}: ${e.key.endsWith('URL') ? 'Image reference (hidden)' : e.value}',
            )
            .join('\n');
  Future<void> _people(
    BuildContext context,
    LibraryModel model,
    ItemInfo? info,
  ) async {
    final people = {
      ...EntertainmentStore.words(info?.cast ?? ''),
      ...EntertainmentStore.words(info?.director ?? ''),
    }.toList();
    final person = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Cached cast and directors'),
        children: [
          if (people.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No cast or director metadata is cached.'),
            ),
          for (final person in people)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, person),
              child: Text(person),
            ),
        ],
      ),
    );
    if (person == null || !context.mounted) return;
    final titles = model.allOrganizedLibrary.titles
        .where(
          (t) => {
            ...EntertainmentStore.words(t.info?.cast ?? ''),
            ...EntertainmentStore.words(t.info?.director ?? ''),
          }.contains(person),
        )
        .toList();
    await showDialog<void>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text('In your library: $person'),
        children: [
          for (final title in titles)
            SimpleDialogOption(
              onPressed: () {
                Navigator.pop(c);
                openItem(context, title.item);
              },
              child: Text(title.item.name),
            ),
          if (titles.isEmpty) const Text('No matching cached titles.'),
        ],
      ),
    );
  }
}

class EntertainmentBackdrop extends StatelessWidget {
  const EntertainmentBackdrop({
    super.key,
    required this.item,
    required this.child,
  });
  final Item item;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>(),
        asset =
            EntertainmentStore(model.db.raw)
                    .get('title', libraryKey(item))['backdropAsset']
                as String?;
    if (asset == null) return child;
    return FutureBuilder<Uint8List?>(
      future: context.read<CoreServices>().backgroundAssets.read(asset),
      builder: (_, s) => s.data == null
          ? child
          : Image.memory(
              s.data!,
              fit: BoxFit.cover,
              errorBuilder: (_, error, stack) => child,
            ),
    );
  }
}
