import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/bstv/identity.dart';
import 'package:iptvmac/bstv/interface_colors_screen.dart';
import 'package:iptvmac/ui/settings_screen.dart';
import 'package:iptvmac/ui/streaming_hub.dart';
import 'package:iptvmac/ui/demo_session.dart';
import 'package:iptvmac/ui/section_workspace.dart';

import '../app/harness.dart';

Future<void> open(WidgetTester t, Widget child) async {
  Navigator.of(t.element(find.byType(Scaffold).first))
      .push(MaterialPageRoute<void>(builder: (_) => child));
  await settle(t, 3);
  await t.pumpAndSettle();
}

Future<void> select(WidgetTester t, String id) async {
  final target = find.byKey(Key('workspace-category-$id'));
  if (target.evaluate().isEmpty) {
    final group = const {'storage-locations': 'Data & Storage', 'profiles': 'Appearance', 'colors': 'Appearance', 'appearance': 'Appearance'}[id];
    if (group != null) {
      final category = find.byKey(ValueKey('workspace-group-$group'));
      await t.ensureVisible(category);
      await t.tap(category);
      await t.pumpAndSettle();
    }
  }
  await t.ensureVisible(target);
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> edit(WidgetTester t, [String hex = '#FF123456']) async {
  final field = find.byKey(const Key('color-background'));
  await t.scrollUntilVisible(
    field,
    260,
    scrollable: find
        .descendant(
          of: find.byKey(const Key('interface-colors-list')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await t.pumpAndSettle();
  await t.tap(field);
  await t.pumpAndSettle();
  expect(find.widgetWithText(TextField, 'Red'), findsOneWidget);
  expect(find.widgetWithText(TextField, 'Green'), findsOneWidget);
  expect(find.widgetWithText(TextField, 'Blue'), findsOneWidget);
  await t.enterText(
    find.widgetWithText(TextField, 'HEX (AARRGGBB or RRGGBB)'),
    hex,
  );
  await t.tap(find.text('Apply').last);
  await t.pumpAndSettle();
}

Future<void> action(WidgetTester t, String text) async {
  final target = find.text(text);
  if (target.hitTestable().evaluate().isEmpty) {
    final list = find.byKey(const Key('interface-colors-list'));
    if (target.evaluate().isEmpty && list.evaluate().isNotEmpty) {
      final scroll = find.descendant(of: list, matching: find.byType(Scrollable)).first;
      // Apply/Cancel are in the header. Return to the start of the list
      // before looking for these lazily constructed controls.
      final position = t.state<ScrollableState>(scroll).position;
      position.jumpTo(position.minScrollExtent);
      await t.pumpAndSettle();
      if (target.evaluate().isEmpty) {
        await t.scrollUntilVisible(target, 120, scrollable: scroll);
      }
    }
    expect(target, findsWidgets);
    await Scrollable.ensureVisible(t.element(target.first), alignment: .5);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsWidgets);
  await t.tap(target.hitTestable().first);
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
      'embedded colors preserve navigation and responsive controls at $size',
      (t) async {
        final h = await Harness.create(t, withAccount: true, sync: true);
        await h.pumpApp(t, size: size, textScale: size.height == 390 ? 2 : 1);
        await open(t, const SettingsScreen(initialCategory: 'colors'));
        final screen = t.widget<InterfaceColorsScreen>(
          find.byType(InterfaceColorsScreen),
        );
        expect(screen.embedded, isTrue);
        final route = ModalRoute.of(
          t.element(find.byType(SettingsScreen).first),
        );
        expect(
          ModalRoute.of(t.element(find.byType(InterfaceColorsScreen))),
          same(route),
        );
        expect(
          find.byKey(const Key('workspace-category-colors')),
          findsOneWidget,
        );
        await action(t, 'Apply');
        expect(find.byType(InterfaceColorsScreen), findsOneWidget);
        expect(find.byType(SectionWorkspace), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'draft preview, RGB/HEX and inline Apply preserve saved theme until Apply',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t, size: const Size(1440, 900));
      final original = h.model.prefs.bstvTheme, calls = h.provider.calls.length;
      await open(t, const SettingsScreen(initialCategory: 'colors'));
      final route = ModalRoute.of(
        t.element(find.byType(InterfaceColorsScreen)),
      );
      await edit(t);
      expect(h.model.prefs.bstvTheme.encode(), original.encode());
      expect(find.text('Live appearance preview'), findsOneWidget);
      await action(t, 'Apply');
      expect(h.model.prefs.bstvTheme.colors.values['background'], 0xFF123456);
      expect(h.model.prefs.bstvTheme.layouts.keys, original.layouts.keys);
      expect(
        ModalRoute.of(t.element(find.byType(InterfaceColorsScreen))),
        same(route),
      );
      expect(h.provider.calls.length, calls);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Cancel discards inline draft without popping Settings', (
    t,
  ) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.pumpApp(t, size: const Size(1440, 900));
    final original = h.model.prefs.bstvTheme.encode();
    await open(t, const SettingsScreen(initialCategory: 'colors'));
    await edit(t);
    await action(t, 'Cancel');
    await action(t, 'Discard');
    expect(find.byType(InterfaceColorsScreen), findsOneWidget);
    expect(h.model.prefs.bstvTheme.encode(), original);
    expect(find.textContaining('Unsaved changes'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'category navigation protects drafts and preserves both choices',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t, size: const Size(1440, 900));
      await open(t, const SettingsScreen(initialCategory: 'colors'));
      await edit(t);
      await select(t, 'appearance');
      expect(find.text('Discard color changes?'), findsOneWidget);
      await action(t, 'Keep Editing');
      expect(find.byType(InterfaceColorsScreen), findsOneWidget);
      await select(t, 'appearance');
      await action(t, 'Discard');
      expect(find.byType(InterfaceColorsScreen), findsNothing);
      await select(t, 'colors');
      expect(find.textContaining('Unsaved changes'), findsNothing);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Settings detail categories remain on the same route', (t) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.pumpApp(t, size: const Size(1440, 900));
    await open(t, const SettingsScreen(initialCategory: 'colors'));
    final route = ModalRoute.of(t.element(find.byType(SettingsScreen).first));
    for (final id in ['storage-locations', 'profiles', 'colors']) {
      await select(t, id);
      final panel = find.byType(SectionWorkspace);
      expect(ModalRoute.of(t.element(panel)), same(route));
      expect(t.takeException(), isNull);
    }
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('remote enters only the active inline color panel', (t) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.pumpApp(t, size: const Size(1440, 900));
    isTelevision = true;
    await open(t, const SettingsScreen(initialCategory: 'appearance'));
    final tile = find.byKey(const Key('workspace-category-colors'));
    await t.ensureVisible(tile);
    t.widget<ChoiceChip>(tile).focusNode!.requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pumpAndSettle();
    final focused = FocusManager.instance.primaryFocus?.context;
    expect(
      focused?.findAncestorWidgetOfExactType<InterfaceColorsScreen>(),
      isNotNull,
    );
    expect(
      find.byKey(const Key('workspace-category-appearance')),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'primary streaming navigation remains available and guards color drafts',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t, size: const Size(1440, 900));
      await open(t, const StreamingHubShell());
      final settings = find.byKey(const Key('hub-nav-Settings'));
      await t.ensureVisible(settings);
      await t.tap(settings);
      await settle(t, 3);
      await t.pumpAndSettle();
      await select(t, 'colors');
      await edit(t);
      final home = find.byKey(const Key('hub-nav-Home'));
      await t.ensureVisible(home);
      await t.tap(home);
      await t.pumpAndSettle();
      expect(find.text('Discard color changes?'), findsOneWidget);
      await action(t, 'Keep Editing');
      expect(find.byType(InterfaceColorsScreen), findsOneWidget);
      await t.tap(home);
      await t.pumpAndSettle();
      await action(t, 'Discard');
      expect(find.byType(InterfaceColorsScreen), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Demo uses the same inline editor with isolated preferences', (
    t,
  ) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.pumpApp(t, size: const Size(1440, 900));
    final original = h.model.prefs.bstvTheme.encode(), demo = DemoSession();
    await demo.initialize();
    await open(
      t,
      ChangeNotifierProvider<LibraryModel>.value(
        value: demo.model,
        child: SettingsScreen(demo: demo, initialCategory: 'colors'),
      ),
    );
    await edit(t, '#FF654321');
    await action(t, 'Apply');
    expect(demo.model.prefs.bstvTheme.colors.values['background'], 0xFF654321);
    expect(h.model.prefs.bstvTheme.encode(), original);
    await t.pumpWidget(const SizedBox());
    demo.dispose();
  });
  if (BstvIdentity.name == 'BattleStation TV') {
    for (final size in [
      const Size(390, 844),
      const Size(820, 900),
      const Size(1440, 900),
    ]) {
      testWidgets('approved BSTV navigation logo precedes title at $size', (
        t,
      ) async {
        final h = await Harness.create(t, withAccount: true, sync: true);
        await h.pumpApp(t, size: size);
        await open(t, const StreamingHubShell());
        final logo = find.byKey(const Key('bstv-navigation-logo')),
            title = find.byKey(const Key('bstv-navigation-title'));
        expect(logo, findsOneWidget);
        expect(title, findsOneWidget);
        expect(
          (t.widget<Image>(logo).image as AssetImage).assetName,
          'assets/icon/icon.png',
        );
        expect(t.getCenter(logo).dx, lessThan(t.getCenter(title).dx));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
