import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/core/entertainment_evolution.dart';
import 'package:iptvmac/ui/entertainment_studio.dart';

import '../app/harness.dart';

void main() {
  for (final size in [
    const Size(390, 844),
    const Size(1280, 800),
    const Size(800, 390),
  ]) {
    testWidgets(
      'local studio remains usable at $size and 250% text without provider requests',
      (t) async {
        final h = await Harness.create(t, withAccount: true, sync: true);
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = size;
        t.platformDispatcher.textScaleFactorTestValue = 2.5;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final calls = h.provider.calls.length;
        await t.pumpWidget(
          ChangeNotifierProvider<LibraryModel>.value(
            value: h.model,
            child: MaterialApp(
              home: Scaffold(
                body: EntertainmentStudio(initialTab: 'Metadata & Ratings'),
              ),
            ),
          ),
        );
        await settle(t, 3);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(find.text('Metadata & Ratings'), findsWidgets);
        expect(h.provider.calls.length, calls);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'actual named-watchlist dialog persists a group without changing the default watchlist',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1280, 900);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        ChangeNotifierProvider<LibraryModel>.value(
          value: h.model,
          child: MaterialApp(
            home: Scaffold(body: EntertainmentStudio(initialTab: 'Watchlists')),
          ),
        ),
      );
      await settle(t, 3);
      await t.pumpAndSettle();
      await t.tap(find.text('New watchlist'));
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const ValueKey('evolution-field-Name')),
        'Movie night',
      );
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      final groups = EntertainmentStore(h.model.db.raw)
          .sortedGroups(h.model.organizedLibrary, watchlists: true);
      expect(groups.single.name, 'Movie night');
      expect(h.model.db.raw.select('SELECT * FROM library_watchlist'), isEmpty);
      expect(find.text('Movie night'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
