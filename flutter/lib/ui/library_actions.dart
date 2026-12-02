import 'package:iptvmac/ui/page_notice.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/core/library_organizer.dart';
import 'package:iptvmac/core/models.dart';

import 'settings_screen.dart' show confirm;
import 'tv.dart';

Future<void> changeLibrary(BuildContext context, VoidCallback change) async {
  try {
    change();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showPageNotice(
        const SnackBar(
          content: Text('Library could not be updated. Please try again.'),
        ),
      );
    }
  }
}

Future<(String, String)?> collectionNameDialog(
  BuildContext context, {
  String name = '',
  String description = '',
}) => showDialog<(String, String)>(
  context: context,
  builder: (_) => _CollectionNameDialog(name: name, description: description),
);

class _CollectionNameDialog extends StatefulWidget {
  const _CollectionNameDialog({required this.name, required this.description});
  final String name, description;
  @override
  State<_CollectionNameDialog> createState() => _CollectionNameDialogState();
}

class _CollectionNameDialogState extends State<_CollectionNameDialog> {
  late final title = TextEditingController(text: widget.name),
      detail = TextEditingController(text: widget.description);
  String? error;
  @override
  void dispose() {
    title.dispose();
    detail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.name.isEmpty ? 'Create collection' : 'Edit collection'),
    content: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TvEditable(
              builder: (_, node, readOnly, done) => TextField(
                key: const Key('collection-name'),
                controller: title,
                focusNode: node,
                readOnly: readOnly,
                onSubmitted: (_) => done(),
                maxLength: 120,
                decoration: InputDecoration(
                  labelText: 'Collection name',
                  errorText: error,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TvEditable(
              builder: (_, node, readOnly, done) => TextField(
                controller: detail,
                focusNode: node,
                readOnly: readOnly,
                onSubmitted: (_) => done(),
                maxLength: 2000,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                ),
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (title.text.trim().isEmpty) {
            setState(() => error = 'Enter a collection name.');
            return;
          }
          Navigator.pop(context, (title.text.trim(), detail.text.trim()));
        },
        child: const Text('Save'),
      ),
    ],
  );
}

Future<void> addTitleToCollection(BuildContext context, Item item) async {
  final model = context.read<LibraryModel>();
  final collections = model.db.read(
    (db) => [
      for (final row in db.select(
        'SELECT c.id,c.name,COUNT(e.streamId) count FROM library_collection c LEFT JOIN library_collection_entry e ON c.id=e.collectionId WHERE c.accountId=? GROUP BY c.id ORDER BY c.name COLLATE NOCASE',
        [item.accountId],
      ))
        (
          id: row['id'] as String,
          name: row['name'] as String,
          count: row['count'] as int,
        ),
    ],
  );
  final chosen = await showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('Add to collection'),
      content: SizedBox(
        width: 440,
        height: 320,
        child: ListView(
          children: [
            const ListTile(
              title: Text('Collections stay with this provider account.'),
            ),
            for (final c in collections)
              ListTile(
                title: Text(c.name),
                subtitle: Text('${c.count} saved titles'),
                onTap: () => Navigator.pop(dialog, c.id),
              ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Create collection'),
              onTap: () => Navigator.pop(dialog, '__new'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );
  if (chosen == null || !context.mounted) return;
  var id = chosen;
  if (chosen == '__new') {
    final value = await collectionNameDialog(context);
    if (value == null || !context.mounted) return;
    await changeLibrary(
      context,
      () => model.editLibrary((db) {
        id = LibraryOrganizer.createCollection(
          db,
          item.accountId,
          value.$1,
          description: value.$2,
        );
        LibraryOrganizer.addToCollection(db, id, item);
      }),
    );
  } else {
    await changeLibrary(
      context,
      () => model.editLibrary(
        (db) => LibraryOrganizer.addToCollection(db, id, item),
      ),
    );
  }
}

Future<void> libraryTitleAction(
  BuildContext context,
  Item item,
  String action,
) async {
  final model = context.read<LibraryModel>();
  if (action == 'collection') {
    await addTitleToCollection(context, item);
    return;
  }
  if (action == 'clear') {
    if (!await confirm(
      context,
      title: 'Mark unwatched / clear progress',
      message: 'Remove viewing history, manual watched marks and saved progress for this title and its cached episodes? Favorites, collections and media files stay.',
      action: 'Clear progress',
    )) {
      return;
    }
    if (!context.mounted) return;
  }
  await changeLibrary(context, () {
    switch (action) {
      case 'watchlist':
        model.toggleWatchlist(item);
      case 'watched':
        model.editLibrary((d) => LibraryOrganizer.markWatched(d, item));
      case 'clear':
        model.editLibrary((d) => LibraryOrganizer.clearTitleHistory(d, item));
      case 'hide':
        model.removeFromContinue(item);
    }
  });
}

class LibrarySaveActions extends StatelessWidget {
  const LibrarySaveActions({super.key, required this.item});
  final Item item;
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>(),
        saved = model.isWatchlisted(item);
    if (item.type == ItemType.live) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          key: Key('watchlist-${item.id}'),
          onPressed: () => libraryTitleAction(context, item, 'watchlist'),
          icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
          label: Text(saved ? 'In watchlist' : 'Watchlist'),
        ),
        OutlinedButton.icon(
          onPressed: () => addTitleToCollection(context, item),
          icon: const Icon(Icons.playlist_add),
          label: const Text('Collection'),
        ),
      ],
    );
  }
}

class LibraryItemMenu extends StatelessWidget {
  const LibraryItemMenu({
    super.key,
    required this.item,
    this.extra = const [],
    this.onExtra,
  });
  final Item item;
  final List<PopupMenuEntry<String>> extra;
  final ValueChanged<String>? onExtra;
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>();
    return PopupMenuButton<String>(
      tooltip: 'Manage ${item.name}',
      onSelected: (value) {
        if (value.startsWith('extra:')) {
          onExtra?.call(value);
        } else {
          libraryTitleAction(context, item, value);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'watchlist',
          child: Text(
            model.isWatchlisted(item)
                ? 'Remove from watchlist'
                : 'Add to watchlist',
          ),
        ),
        const PopupMenuItem(
          value: 'collection',
          child: Text('Add to collection'),
        ),
        const PopupMenuItem(
          value: 'watched',
          child: Text('Mark watched locally'),
        ),
        const PopupMenuItem(
          value: 'clear',
          child: Text('Mark unwatched / clear history & progress'),
        ),
        const PopupMenuItem(
          value: 'hide',
          child: Text('Hide from Continue Watching'),
        ),
        ...extra,
      ],
    );
  }
}
