import 'settings_test_navigation.dart';
import 'dart:convert';

import 'package:iptvmac/app/app.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:provider/provider.dart';

import 'package:iptvmac/ui/settings_screen.dart';
import 'package:iptvmac/ui/demo_preview_screen.dart';

import 'package:iptvmac/bstv/interface_presets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/bstv/customize_screen.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/bstv/interface_layout.dart';
import 'package:iptvmac/bstv/studio_workspace.dart';
import 'package:iptvmac/ui/cinematic_hero.dart';
import 'package:iptvmac/ui/streaming_hub.dart';
import 'package:iptvmac/core/models.dart';

import '../app/harness.dart';

Future<void> route(WidgetTester t, Widget child) async {
  Navigator.of(t.element(find.byType(Scaffold).first))
      .push(MaterialPageRoute<void>(builder: (_) => Scaffold(body: child)));
  await settle(t, 3);
}

void main() {
  tearDown(() => isTelevision = false);
  testWidgets(
    'adaptive phone opens streaming home and Studio owns its Material',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.model.applyBstvTheme(h.model.prefs.bstvTheme.withInterface(const InterfaceLayout()));
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      await t.pumpWidget(IptvApp(model: h.model));
      await settle(t, 3);
      expect(find.byKey(const Key('mobile-hub-navigation')), findsOneWidget);
      Navigator.of(t.element(find.byType(Scaffold).first)).push(
        MaterialPageRoute<void>(builder: (_) => const BstvCustomizeScreen()),
      );
      await settle(t, 3);
      expect(find.byKey(const Key('studio-search')), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  test('schema 8 themes migrate, hero and display preferences roundtrip', () {
    final theme = BstvInterfacePreset.all.first.buildTheme();
    final old = theme.toJson();
    old['version'] = 8;
    (old['interface'] as Map).remove('heroPresentation');
    expect(
      BstvThemePackage.decode(jsonEncode(old)).interface.heroPresentation,
      'single',
    );
    final next = theme.withInterface(
      theme.interface.copyWith(heroPresentation: 'dual', movies: 'list'),
    );
    expect(
      BstvThemePackage.decode(next.encode()).interface.heroPresentation,
      'dual',
    );
    expect(BstvThemePackage.decode(next.encode()).interface.movies, 'list');
    expect(
      () => InterfaceLayout.fromJson({'heroPresentation': 'script'}),
      throwsFormatException,
    );
  });
  for (final size in [const Size(390, 844), const Size(1280, 720)]) {
    testWidgets('cinematic dual adapts at $size without provider fetches', (
      t,
    ) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t, size: size);
      await h.model.applyBstvTheme(
        h.model.prefs.bstvTheme.withInterface(
          h.model.prefs.bstvTheme.interface.copyWith(heroPresentation: 'dual'),
        ),
      );
      final items = h.model.db.raw
          .select("SELECT * FROM item WHERE type='movie' LIMIT 2")
          .map(Item.fromRow)
          .toList();
      final calls = h.provider.calls.length;
      await route(
        t,
        CinematicHero(key: const Key("hero-under-test"), items: items),
      );
      expect(
        find.text('View Details'),
        size.width >= 680 ? findsNWidgets(2) : findsOneWidget,
      );
      expect(h.provider.calls.length, calls);
      expect(
        find.descendant(
          of: find.byKey(const Key("hero-under-test")),
          matching: find.text(items.first.name),
        ),
        findsOneWidget,
        reason: 'Missing artwork must not duplicate the hero heading',
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
  testWidgets('Studio search, Advanced and restore stay accessible', (t) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.pumpApp(t, size: const Size(900, 800));
    await route(t, const BstvCustomizeScreen());
    expect(find.byType(StudioWorkspace), findsOneWidget);
    await t.tap(find.byKey(const Key('studio-category-colors')));
    await t.pump();
    expect(find.byKey(const Key('studio-panel-colors')), findsOneWidget);
    expect(find.byKey(const Key('hero-presentation')), findsNothing);
    await t.tap(find.byKey(const Key('studio-category-overview')));
    await t.pump();

    expect(find.text('Customization Studio'), findsOneWidget);
    expect(find.byKey(const Key('hero-presentation')), findsOneWidget);
    await t.tap(find.text('Advanced'));
    await t.pump();
    await t.enterText(
      find.byKey(const Key('studio-search')),
      'missing section',
    );
    await t.pump();
    expect(find.textContaining('No matching sections'), findsOneWidget);
    await t.tap(find.text('Show import, export & restore actions'));
    await t.pump();
    expect(find.text('Share & Restore'), findsNWidgets(2));
    await t.tap(find.text('Simple'));
    await t.pump();
    expect(find.byKey(const Key('hero-presentation')), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Settings and appearance share one workspace without changing theme', (t) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.pumpApp(t, size: const Size(1100, 800));
    final original = h.model.prefs.bstvTheme.encode();
    await route(t, const SettingsScreen(initialCategory: 'appearance'));
    expect(find.byKey(const Key('workspace-category-appearance')), findsOneWidget);
    expect(find.byKey(const Key('hero-presentation')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('workspace-category-colors')));
    await t.tap(find.byKey(const Key('workspace-category-colors')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('hero-presentation')), findsNothing);
    expect(h.model.prefs.bstvTheme.encode(), original);
    await openSettingsTab(t, 'general');
    await t.pumpAndSettle();
    expect(h.model.prefs.bstvTheme.encode(), original);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Demo entry is safe with an existing account', (t) async {
    final h = await Harness.create(
      t, withAccount: true, sync: true, appVersion: '2.9.0+12',
    );
    await h.pumpApp(t, size: const Size(1000, 900));
    final original = h.model.prefs.bstvTheme.encode();
    final accounts = h.model.accounts.length;
    await route(t, const SettingsScreen(section: 'Help, Privacy & Updates'));
    final entry = find.byKey(const Key('open-private-demo'));
    await t.ensureVisible(entry);
    await t.tap(entry);
    await settle(t, 8);
    expect(find.byType(DemoPreviewScreen), findsOneWidget);
    final innerApp = find.descendant(
      of: find.byType(DemoPreviewScreen),
      matching: find.byType(MaterialApp),
    );
    expect(innerApp, findsOneWidget);
    final demoModel = t.element(innerApp).read<LibraryModel>();
    expect(demoModel, isNot(same(h.model)));
    expect(demoModel.updater.installed?.key, '2.9.0+12');
    expect(demoModel.updater.simulationOnly, isTrue);
    expect(h.model.updater.simulationOnly, isFalse);
    expect(h.model.accounts.length, accounts);
    expect(h.model.prefs.bstvTheme.encode(), original);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    h.model.dispose();
    h.db.close();
  });
  testWidgets('phone More retains Settings without a separate Customize tab', (t) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.pumpApp(t, size: const Size(390, 844));
    await route(t, const StreamingHubShell());
    expect(find.byKey(const Key('mobile-hub-navigation')), findsOneWidget);
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Settings'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Customize'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
