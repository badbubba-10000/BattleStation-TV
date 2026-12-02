import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/app/app.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/bstv/identity.dart';
import 'package:iptvmac/bstv/interface_layout.dart';
import 'package:iptvmac/bstv/interface_presets.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/bstv/dashboard_editor_model.dart';
import 'package:iptvmac/bstv/dashboard_model.dart';
import 'package:iptvmac/bstv/dashboard_remote_tools.dart';
import 'package:iptvmac/ui/streaming_hub.dart';
import 'package:iptvmac/ui/browse_screen.dart';
import 'package:iptvmac/ui/item_views.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/ui/source_form.dart';
import 'package:iptvmac/ui/tv_density.dart';

import '../app/harness.dart';

void main() {
  setUp(() => isTelevision = true);
  tearDown(() => isTelevision = false);
  test('TV preferences roundtrip, old themes keep adaptive behavior', () {
    final old = InterfaceLayout.fromJson({});
    expect(old.presentation, 'adaptive');
    final value = InterfaceLayout.fromJson(
      old
          .copyWith(
            presentation: 'streaming',
            tvDensity: 'compact',
            focusWidth: 1.5,
            focusRadius: 12,
          )
          .toJson(),
    );
    expect(value.presentation, 'streaming');
    expect(value.focusWidth, 1.5);
    expect(value.tvDensity, 'compact');
    expect(
      () => InterfaceLayout.fromJson({'focusWidth': double.nan}),
      throwsFormatException,
    );
    expect(
      () => InterfaceLayout.fromJson({'tvDensity': 'invisible'}),
      throwsFormatException,
    );
    expect(
      TvDensity.scale('extraCompact'),
      lessThan(TvDensity.scale('standard')),
    );
  });
  testWidgets('Streaming Hub opens the full vertical VOD grid even for a carousel preset', (t) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.model.applyBstvTheme(h.model.prefs.bstvTheme.withInterface(
      const InterfaceLayout(presentation: 'streaming', movies: 'carousel', series: 'carousel'),
    ));
    final account = h.model.account!.id!;
    h.db.write((d) {
      for (final type in [ItemType.movie, ItemType.series]) {
        for (var i = 0; i < 80; i++) {
          Item(accountId: account, type: type, name: 'Catalog $i', streamId: 'catalog-$i').insert(d);
        }
      }
    });
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1280, 720);
    addTearDown(t.view.reset);
    await t.pumpWidget(IptvApp(model: h.model, locale: const Locale('en')));
    await settle(t, 6);
    for (final label in ['Movies', 'Series']) {
      await t.tap(find.byKey(ValueKey('hub-nav-$label')));
      await settle(t, 6);
      expect(h.model.selectedCategory, '__all');
      expect(h.model.showCategoryIndex, isFalse);
      expect(find.byType(BrowseScreen), findsOneWidget);
      final grid = t.widget<PosterGridSliver>(find.byType(PosterGridSliver));
      expect(grid.items.length, greaterThanOrEqualTo(80));
      final scroll = find.descendant(of: find.byType(ResultsView), matching: find.byType(CustomScrollView));
      expect(t.widget<CustomScrollView>(scroll).scrollDirection, Axis.vertical);
      await t.drag(scroll, const Offset(0, -500));
      await settle(t, 3);
      expect(t.takeException(), isNull);
    }
    await t.pumpWidget(const SizedBox());
  });

  test('Streaming Hub preset is portable without branding or credentials', () {
    final preset = BstvInterfacePreset.all.singleWhere(
      (p) => p.name == 'Streaming Hub',
    );
    final theme = BstvThemePackage.decode(preset.buildTheme().encode());
    expect(theme.interface.presentation, 'streaming');
    expect(theme.layouts, isEmpty);
    expect(theme.encode(), isNot(contains('password')));
  });
  for (final size in [const Size(1280, 720), const Size(1920, 1080)]) {
    testWidgets('TV hub labels and remote navigation at $size', (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      await t.pumpWidget(IptvApp(model: h.model, locale: const Locale('en')));
      await settle(t, 4);
      expect(find.byType(StreamingHubShell), findsOneWidget);
      for (final label in [
        'Home',
        'Movies',
        'Series',
        'Library',
        'Favorites',
        'Downloads',
        'Search',
        'Settings',
      ]) {
        final button = find.byKey(ValueKey('hub-nav-$label'));
        await t.scrollUntilVisible(
          button,
          100,
          scrollable: find
              .descendant(
                of: find.byKey(const Key('hub-sidebar')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(button, findsOneWidget);
      }
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('hub-nav-Movies')),
        -120,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('hub-sidebar')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      if (BstvIdentity.name == 'GET ETV') {
        expect(find.byKey(const ValueKey('hub-nav-Live TV')), findsNothing);
        expect(find.byKey(const ValueKey('hub-nav-Guide')), findsNothing);
      }
      t
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(const Key('hub-sidebar')),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position
          .jumpTo(0);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(const ValueKey('hub-nav-Movies')));
      await settle(t, 2);
      expect(find.byType(StreamingBrowse), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pump(const Duration(milliseconds: 200));
      expect(FocusManager.instance.primaryFocus?.context?.mounted, isTrue);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
  testWidgets('TV sidebar has one stop per entry and remote reaches both ends', (t) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.model.applyBstvTheme(h.model.prefs.bstvTheme.withInterface(const InterfaceLayout(presentation: 'streaming')));
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1280, 720);
    addTearDown(t.view.reset);
    await t.pumpWidget(IptvApp(model: h.model, locale: const Locale('en')));
    await settle(t, 6);
    final labels = [
      'Home', 'Movies', 'Series', 'Live TV',
      if (BstvIdentity.name != 'GET ETV') 'Guide',
      'DVR', 'Library', 'Favorites', 'Downloads', 'Search', 'Settings',
    ];
    String? focusedLabel() => FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<HubNavigationButton>()?.label;
    // Start on Home without assuming an input device's initial focus state.
    final home = find.byKey(const ValueKey('hub-nav-Home'));
    await t.tap(home);
    await settle(t, 4);
    final homeNodes = FocusManager.instance.rootScope.traversalDescendants.where(
      (n) => n.context?.findAncestorWidgetOfExactType<HubNavigationButton>()?.label == 'Home',
    ).toList();
    expect(homeNodes, hasLength(1));
    homeNodes.single.requestFocus();
    await t.pump();
    expect(focusedLabel(), 'Home');
    for (final label in labels.skip(1)) {
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await settle(t, 4);
      expect(focusedLabel(), label);
    }
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await settle(t, 4);
    expect(focusedLabel(), 'Settings');
    for (final label in labels.reversed.skip(1)) {
      await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await settle(t, 4);
      expect(focusedLabel(), label);
    }
    await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await settle(t, 4);
    expect(focusedLabel(), 'Home');
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await settle(t, 4);
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await settle(t, 6);
    expect(find.byType(StreamingBrowse), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settle(t, 4);
    expect(focusedLabel(), isNull);
    expect(FocusManager.instance.primaryFocus?.context?.mounted, isTrue);
    await t.binding.handlePopRoute();
    await settle(t, 6);
    expect(find.byType(StreamingHome), findsOneWidget);
    expect(focusedLabel(), 'Home');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('phone Streaming Hub uses a drawer, not a TV rail', (t) async {
    isTelevision = false;
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.model.applyBstvTheme(
      h.model.prefs.bstvTheme.withInterface(
        const InterfaceLayout(presentation: 'streaming'),
      ),
    );
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(IptvApp(model: h.model));
    await settle(t, 3);
    expect(find.byKey(const Key('mobile-hub-navigation')), findsOneWidget);
    expect(find.byKey(const ValueKey('hub-nav-Home')), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('remote editor moves and resizes with undo', (t) async {
    final e = DashboardEditorModel(
      DashboardLayout(
        device: DashboardDevice.desktop,
        widgets: [
          DashboardInstance(
            id: 'one',
            kind: DashboardKind.movies,
            width: 400,
            height: 300,
          ),
        ],
      ),
    );
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardRemoteTools(
            editor: e,
            selected: 'one',
            onSelected: (_) {},
            configure: (_) {},
          ),
        ),
      ),
    );
    await t.tap(find.text('Right'));
    await t.pump();
    expect(e.draft.widgets.single.x, greaterThan(0));
    expect(e.canUndo, isTrue);
    e.undo();
    expect(e.draft.widgets.single.x, 0);
    await t.ensureVisible(find.text('Wider'));
    await t.tap(find.text('Wider'));
    expect(e.draft.widgets.single.width, greaterThan(400));
    e.undo();
    expect(e.draft.widgets.single.width, 400);
    e.dispose();
  });
  testWidgets('TV source action is in the scrollable form and keeps password', (
    t,
  ) async {
    final h = await Harness.create(t);
    await h.pumpApp(t, size: const Size(1280, 720));
    final ctx = t.element(find.byType(Scaffold).first);
    Navigator.of(
      ctx,
    ).push(MaterialPageRoute<void>(builder: (_) => const SourceFormScreen()));
    await settle(t, 3);
    final scaffold = t.widget<Scaffold>(find.byType(Scaffold).last);
    expect(scaffold.bottomNavigationBar, isNull);
    final pass = find.byKey(const Key('field-password'));
    await t.ensureVisible(pass);
    t.widget<TextField>(pass).focusNode!.requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await t.pump();
    await t.enterText(pass, 'synthetic');
    await t.pump();
    final field = t.widget<TextField>(pass);
    expect(field.controller?.text, 'synthetic');
    expect(find.byTooltip('Show password'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
