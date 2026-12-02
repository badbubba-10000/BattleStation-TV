import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/core/item_info.dart';
import 'package:iptvmac/core/library_organizer.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/ui/discovery_screen.dart';
import 'package:iptvmac/ui/library_screen.dart';

import '../app/harness.dart';

Future<void> open(WidgetTester t, Widget page) async {
  Navigator.of(t.element(find.byType(Scaffold).first))
      .push(MaterialPageRoute<void>(builder: (_) => Scaffold(body: page)));
  await t.pumpAndSettle();
}

void main() {
  for (final size in [
    const Size(390, 844),
    const Size(800, 390),
    const Size(1440, 900),
  ]) {
    testWidgets(
      'discovery and Surprise Me work at $size without provider refresh',
      (t) async {
        final h = await Harness.create(t, withAccount: true, sync: true);
        await h.pumpApp(t, size: size);
        final calls = h.provider.calls.length;
        await open(t, DiscoveryPanel(data: h.model.organizedLibrary));
        await t.tap(find.byKey(const Key('surprise-me')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('surprise-title')), findsOneWidget);
        expect(find.text('Open Details'), findsOneWidget);
        await t.tap(find.text('Close'));
        await t.pumpAndSettle();
        expect(h.provider.calls.length, calls);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets('Library exposes Discover through the existing workspace', (
    t,
  ) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.pumpApp(t);
    await open(t, const LibraryScreen());
    final discover = find.byKey(const Key('workspace-category-discover'));
    await t.ensureVisible(discover);
    await t.tap(discover);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('discovery-search')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'search reset restores candidates; no-history recommendations stay empty',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t);
      await open(t, DiscoveryPanel(data: h.model.organizedLibrary));
      await t.enterText(
        find.byKey(const Key('discovery-search')),
        'No Such Title 999',
      );
      await t.pump(const Duration(milliseconds: 220));
      await t.pumpAndSettle();
      expect(
        t.widget<FilledButton>(find.byKey(const Key('surprise-me'))).onPressed,
        isNull,
      );
      await t.tap(find.text('Reset Filters'));
      await t.pumpAndSettle();
      expect(
        t.widget<FilledButton>(find.byKey(const Key('surprise-me'))).onPressed,
        isNotNull,
      );
      await t.tap(find.text('Because You Watched'));
      await t.pumpAndSettle();
      expect(find.textContaining('Watch a title to build'), findsOneWidget);
      expect(
        t.widget<FilledButton>(find.byKey(const Key('surprise-me'))).onPressed,
        isNull,
      );
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('saved discovery filters can be saved and reapplied', (t) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.pumpApp(t);
    await open(t, DiscoveryPanel(data: h.model.organizedLibrary));
    final search = find.byKey(const Key('discovery-search'));
    await t.enterText(search, 'Big Movie');
    await t.pump(const Duration(milliseconds: 220));
    await t.pumpAndSettle();
    await t.tap(find.text('Save filters'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'Discard this');
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(h.model.prefs.savedDiscoveryFilters('1'), isEmpty);
    await t.tap(find.text('Save filters'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'My saved filter');
    await t.tap(find.text('Save').last);
    await t.pumpAndSettle();
    expect(h.model.prefs.savedDiscoveryFilters('1'), hasLength(1));
    await t.enterText(search, 'No matching title');
    await t.pump(const Duration(milliseconds: 220));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Saved discovery filters'));
    await t.pumpAndSettle();
    await t.tap(find.text('Apply: My saved filter'));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(search).controller!.text, 'Big Movie');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('large text and metadata recommendations remain scrollable', (
    t,
  ) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.pumpApp(t, size: const Size(800, 390), textScale: 2);
    final items = h.model.organizedLibrary.titles.take(2).toList();
    final seed = LibraryTitle(
      items.first.item,
      info: ItemInfo()..genre = 'Drama',
    )..lastWatched = DateTime(2026);
    final other = LibraryTitle(
      Item(
        accountId: seed.item.accountId,
        type: seed.item.type,
        name: 'A matching title',
        streamId: 'new',
      ),
      info: ItemInfo()..genre = 'Drama',
    );
    await open(
      t,
      DiscoveryPanel(data: OrganizedLibrary([seed, other], [], [])),
    );
    await t.tap(find.text('Because You Watched'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('discovery-count')));
    await t.pumpAndSettle();
    expect(
      find.text(
        '1 matching titles · selected playlists and visible categories only',
      ),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
