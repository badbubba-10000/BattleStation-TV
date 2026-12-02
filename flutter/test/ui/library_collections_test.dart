import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/core/library_organizer.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/ui/downloads_workspace.dart';
import 'package:iptvmac/ui/library_screen.dart';
import 'package:iptvmac/ui/library_workspace.dart';
import 'package:iptvmac/ui/section_workspace.dart';
import 'package:iptvmac/ui/demo_pages.dart';
import 'package:iptvmac/ui/demo_session.dart';

import '../app/harness.dart';

Future<void> open(WidgetTester t, Widget page) async {
  Navigator.of(t.element(find.byType(Scaffold).first))
      .push(MaterialPageRoute<void>(builder: (_) => page));
  await settle(t, 3);
  await t.pumpAndSettle();
}

Future<void> category(WidgetTester t, String id) async {
  final node = find.byKey(Key('workspace-category-$id'));
  await t.ensureVisible(node);
  await t.tap(node);
  await t.pumpAndSettle();
}

void main() {
  tearDown(() {
    isTelevision = false;
    isDesktop = false;
  });
  for (final size in [
    const Size(390, 844),
    const Size(820, 900),
    const Size(1440, 900),
    const Size(800, 390),
  ]) {
    testWidgets(
      'Library workspace adapts without replacing Unified Settings at $size',
      (t) async {
        final h = await Harness.create(t, withAccount: true, sync: true);
        await h.pumpApp(t, size: size);
        final movie = h.model.db.read(
          (d) => Item.fromRows(
            d.select("SELECT * FROM item WHERE type='movie' LIMIT 1"),
          ).single,
        );
        h.model.toggleWatchlist(movie);
        final calls = h.provider.calls.length;
        await open(t, const LibraryScreen());
        expect(find.byType(SectionWorkspace), findsOneWidget);
        await category(t, 'watchlist');
        expect(
          find.descendant(
            of: find.byType(OrganizedLibraryScreen),
            matching: find.text(movie.name),
          ),
          findsWidgets,
        );
        await category(t, 'unwatched');
        expect(find.byKey(const Key('library-search')), findsOneWidget);
        expect(h.provider.calls.length, calls);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'long collection names remain reachable in large-text landscape',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t, size: const Size(800, 390), textScale: 2);
      final item = h.model.organizedLibrary.titles.first.item;
      final id = h.model.editLibrary((d) {
        final id = LibraryOrganizer.createCollection(
          d,
          item.accountId,
          ('A long collection title ' * 6).substring(0, 120),
          description: 'A long collection description ' * 25,
        );
        LibraryOrganizer.addToCollection(d, id, item);
        return id;
      });
      await open(t, CollectionDetails(collectionId: id));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'watchlist changes invalidate the snapshot, appearance changes do not',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t);
      final first = h.model.organizedLibrary;
      h.model.setAppearance('dark');
      expect(identical(first, h.model.organizedLibrary), isTrue);
      h.model.toggleWatchlist(first.titles.first.item);
      expect(identical(first, h.model.organizedLibrary), isFalse);
      expect(h.model.organizedLibrary.titles.first.watchlisted, isTrue);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'create, add titles, rename and cancel deletion through actual collection controls',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t, size: const Size(1280, 900));
      await open(t, const LibraryScreen());
      await category(t, 'collections');
      await t.tap(find.text('Create collection'));
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const Key('collection-name')),
        'Movie night',
      );
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(h.model.organizedLibrary.collections.single.name, 'Movie night');
      await t.tap(find.text('Movie night'));
      await t.pumpAndSettle();
      await t.tap(find.text('Add titles'));
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Big Movie'),
        ),
      );
      await t.pumpAndSettle();
      expect(
        h.model.organizedLibrary.collections.single.available.single.item.name,
        'Big Movie',
      );
      await t.tap(find.byTooltip('Collection options'));
      await t.pumpAndSettle();
      await t.tap(find.text('Rename / edit description'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('collection-name')), 'Weekend');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(h.model.organizedLibrary.collections.single.name, 'Weekend');
      await t.tap(find.byTooltip('Collection options'));
      await t.pumpAndSettle();
      await t.tap(find.text('Delete collection'));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(h.model.organizedLibrary.collections.length, 1);
      expect(
        h.model.db.raw.select("SELECT * FROM item WHERE type='movie'").length,
        2,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'collection reorder callback preserves the correct item index and supports remote moves',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t, size: const Size(1280, 900));
      final titles = h.model.organizedLibrary.titles
          .where((t) => t.item.type == ItemType.movie)
          .toList();
      final id = h.model.editLibrary((d) {
        final id = LibraryOrganizer.createCollection(
          d,
          titles.first.item.accountId,
          'Order',
        );
        for (final title in titles) {
          LibraryOrganizer.addToCollection(d, id, title.item);
        }
        return id;
      });
      await open(t, CollectionDetails(collectionId: id));
      final view = t.widget<ReorderableListView>(
        find.byType(ReorderableListView),
      );
      view.onReorderItem!(0, 1);
      await t.pumpAndSettle();
      expect(
        h.model.organizedLibrary.collections.single.members.first.title!.item,
        titles.last.item,
      );
      await t.tap(find.byTooltip('Move collection item').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Move down'));
      await t.pumpAndSettle();
      expect(
        h.model.organizedLibrary.collections.single.members.first.title!.item,
        titles.first.item,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'secondary Library navigation enters only its active content by TV remote',
    (t) async {
      isTelevision = true;
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t, size: const Size(1280, 720));
      await open(t, const LibraryScreen());
      await category(t, 'watchlist');
      final nav = t.widget<ListTile>(
        find.byKey(const Key('workspace-category-watchlist')),
      );
      nav.focusNode!.requestFocus();
      await t.pump();
      expect(nav.focusNode!.hasFocus, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pumpAndSettle();
      expect(nav.focusNode!.hasFocus, isFalse);
      expect(find.byKey(const Key('library-search')), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'downloads workspace filters actual statuses and rejects Live entries',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DownloadsWorkspace(
              entries: [
                for (final entry in [
                  ('running', ItemType.movie),
                  ('paused', ItemType.movie),
                  ('queued', ItemType.series),
                  ('done', ItemType.movie),
                  ('failed', ItemType.series),
                  ('done', ItemType.live),
                ])
                  TransferWorkspaceEntry(
                    id: '${entry.$1}-${entry.$2.name}',
                    title: entry.$1,
                    type: entry.$2,
                    status: entry.$1,
                    builder: (_) => TransferCard(
                      title: Text('entry-${entry.$1}-${entry.$2.name}'),
                      status: Text(entry.$1),
                      actions: const [],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await category(t, 'active');
      expect(find.text('entry-running-movie'), findsOneWidget);
      expect(find.text('entry-paused-movie'), findsOneWidget);
      expect(find.text('entry-done-live'), findsNothing);
      await category(t, 'failed');
      expect(find.text('entry-failed-series'), findsOneWidget);
      expect(find.text('entry-running-movie'), findsNothing);
      await category(t, 'series');
      expect(find.text('entry-queued-series'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Demo seeds the real watchlist/collection/franchise store and shares download workspace',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t, size: const Size(1000, 800));
      final original = h.model.organizedLibrary,
          calls = h.provider.calls.length,
          demo = DemoSession();
      await demo.initialize();
      expect(demo.model.organizedLibrary.collections, isNotEmpty);
      expect(
        demo.model.organizedLibrary.titles.any((t) => t.watchlisted),
        isTrue,
      );
      expect(demo.model.organizedLibrary.franchises, isNotEmpty);
      demo.transfers.start('Fictional episode', type: ItemType.series);
      await open(
        t,
        ChangeNotifierProvider<LibraryModel>.value(
          value: demo.model,
          child: Scaffold(body: DemoDownloadsPage(session: demo)),
        ),
      );
      expect(find.byType(DownloadsWorkspace), findsOneWidget);
      await category(t, 'series');
      expect(find.text('Fictional episode'), findsOneWidget);
      expect(identical(original, h.model.organizedLibrary), isTrue);
      expect(h.provider.calls.length, calls);
      await t.pumpWidget(const SizedBox());
      demo.dispose();
    },
  );
}
