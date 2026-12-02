import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/bstv/visual_design.dart';
import 'package:iptvmac/bstv/premium_surface.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/bstv/development_appearance.dart';
import 'package:iptvmac/bstv/interface_colors.dart';
import 'package:iptvmac/bstv/identity.dart';
import 'package:iptvmac/ui/settings_screen.dart';
import 'package:iptvmac/ui/section_workspace.dart';

import '../app/harness.dart';

void main() {
  test('old design preferences load unchanged and new values round trip', () {
    final old = VisualDesign.fromJson({'depth': 3, 'posterRadius': 8});
    expect(old.gradientBorders, isFalse);
    expect(old.layeredSurfaces, isFalse);
    expect(old.depth, 3);
    final next = old.copyWith(
      gradientBorders: true,
      layeredSurfaces: true,
      borderWidth: 2,
      borderOpacity: .7,
      panelOpacity: .8,
    );
    expect(VisualDesign.fromJson(next.toJson()).toJson(), next.toJson());
    final theme = BstvThemePackage.defaults().withInterface(
      BstvThemePackage.defaults().interface.copyWith(design: next),
    );
    expect(
      BstvThemePackage.decode(theme.encode()).interface.design.toJson(),
      next.toJson(),
    );
  });
  test('invalid surface fields reject without accepting executable or identity metadata', () {
    for (final map in [
      {'borderWidth': 5},
      {'borderOpacity': -1},
      {'panelOpacity': .4},
      {'gradientBorders': 'true'},
      {'layeredSurfaces': 3},
      {'logo': 'file:///private'},
    ]) {
      expect(() => VisualDesign.fromJson(map), throwsFormatException);
    }
  });
  test('outline shader and controls use actual current colors', () {
    const design = VisualDesign(
      gradientBorders: true,
      layeredSurfaces: true,
      borderWidth: 2,
      borderOpacity: .6,
    );
    final base = design.apply(ThemeData.dark(), 16);
    final result = const InterfaceColors(
      values: {'primary': 0xFF00D9EE, 'secondary': 0xFF079EAB},
    ).apply(base);
    final border = result.cardTheme.shape as GradientCardBorder;
    expect(border.side.width, 2);
    expect(
      border.colors.first.toARGB32(),
      const Color(0xFF00D9EE).withValues(alpha: .6).toARGB32(),
    );
    expect(result.extension<SurfaceFinish>()!.layered, isTrue);
    expect(
      result.filledButtonTheme.style!.overlayColor!.resolve({
        WidgetState.focused,
      }),
      isNotNull,
    );
  });
  test(
    'panel opacity composes with individual alpha and is not compounded',
    () {
      const design = VisualDesign(panelOpacity: .8);
      final base = design.apply(ThemeData.dark(), 12);
      final result = const InterfaceColors(values: {'card': 0x80112233})
          .apply(base);
      expect(result.cardTheme.color!.a, closeTo((128 / 255) * .8, .01));
      expect(design.finish(result).cardTheme.color, result.cardTheme.color);
    },
  );
  test(
    'development looks preserve data-independent layouts and edition identity',
    () {
      final previous = BstvThemePackage.defaults();
      for (final navy in [false, true]) {
        final next = developmentAppearance(previous, navy: navy);
        expect(next.layouts, previous.layouts);
        expect(
          next.interface.navigationOrder,
          previous.interface.navigationOrder,
        );
        expect(next.interface.design.gradientBorders, isTrue);
        expect(next.interface.design.layeredSurfaces, isTrue);
        expect(
          next.colors.values['background'],
          navy ? 0xFF07101F : 0xFF060D18,
        );
        expect(jsonDecode(next.encode()).containsKey('branding'), isFalse);
      }
    },
  );
  testWidgets('development preview cancel preserves the current profile', (
    t,
  ) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.pumpApp(t, size: const Size(1440, 900));
    final before = h.model.prefs.bstvTheme.encode();
    Navigator.of(t.element(find.byType(Scaffold).first)).push(
      MaterialPageRoute<void>(
        builder: (_) => const SettingsScreen(initialCategory: 'appearance'),
      ),
    );
    await settle(t, 3);
    await t.pumpAndSettle();
    final button = find.byKey(const Key('development-appearance'));
    await t.ensureVisible(button);
    await t.pumpAndSettle();
    await t.tap(button);
    await t.pumpAndSettle();
    expect(find.text('Apply appearance'), findsOneWidget);
    await t.tap(find.text('Cancel').last);
    await t.pumpAndSettle();
    expect(h.model.prefs.bstvTheme.encode(), before);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'individual settings search finds Advanced controls from Simple mode',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t, size: const Size(1440, 900));
      Navigator.of(t.element(find.byType(Scaffold).first)).push(
        MaterialPageRoute<void>(
          builder: (_) => const SettingsScreen(initialCategory: 'appearance'),
        ),
      );
      await settle(t, 3);
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const Key('unified-settings-search')),
        'border opacity',
      );
      await t.pumpAndSettle();
      final section = find.byKey(const Key('workspace-category-effects'));
      expect(section, findsOneWidget);
      await t.tap(section);
      await t.pumpAndSettle();
      expect(find.textContaining('Border opacity:'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('About and updates stay inside the workspace with working Back', (
    t,
  ) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.pumpApp(t, size: const Size(1440, 900));
    Navigator.of(t.element(find.byType(Scaffold).first)).push(
      MaterialPageRoute<void>(
        builder: (_) => const SettingsScreen(initialCategory: 'help'),
      ),
    );
    await settle(t, 3);
    await t.pumpAndSettle();
    final about = find.byKey(const Key('about-tile'));
    await t.ensureVisible(about);
    await t.pumpAndSettle();
    await t.tap(about);
    await settle(t, 3);
    await t.pumpAndSettle();
    expect(
      find.byKey(const Key('workspace-category-help')).hitTestable(),
      findsOneWidget,
    );
    expect(find.byType(SectionWorkspace), findsOneWidget);
    final route = ModalRoute.of(
      t.element(find.text('Check for Updates').first),
    );
    expect(
      route!.navigator,
      isNot(Navigator.of(t.element(find.byType(SettingsScreen).first))),
    );
    route.navigator!.pop();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('about-tile')), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'storage overview uses responsive cards with no GET recording entry',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t, size: const Size(1440, 900));
      Navigator.of(t.element(find.byType(Scaffold).first)).push(
        MaterialPageRoute<void>(
          builder: (_) => const SettingsScreen(initialCategory: 'storage'),
        ),
      );
      await settle(t, 3);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('storage-locations-card')), findsOneWidget);
      if (BstvIdentity.name == 'GET ETV') {
        expect(find.textContaining('DVR'), findsNothing);
        expect(find.textContaining('recording'), findsNothing);
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
