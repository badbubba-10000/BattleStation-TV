import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/bstv/interface_colors.dart';
import 'package:iptvmac/bstv/interface_colors_screen.dart';
import 'package:iptvmac/bstv/interface_gradient.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/bstv/cloud_sync_service.dart';
import 'package:iptvmac/bstv/dashboard_sources.dart';
import 'package:iptvmac/bstv/dashboard_model.dart';

import '../app/harness.dart';

void main() {
  test('gradients and palette labels round trip and sensitive free-text labels stay local', () {
    const gradient = InterfaceGradient(
      colors: [0x80112233, 0xffabcdef, 0xff123456],
      radial: true,
      angle: 90,
      x: .25,
      y: -.25,
    );
    final original = BstvThemePackage.defaults().withColors(
      const InterfaceColors(
        gradients: {'hero': gradient},
        palettes: [
          {'primary': 0xff112233},
        ],
        paletteNames: ['Local palette'],
      ),
    );
    final restored = BstvThemePackage.decode(original.encode());
    expect(restored.colors.gradients['hero']!.toJson(), gradient.toJson());
    expect(restored.colors.paletteNames, ['Local palette']);
    expect(restored.colors.gradients['hero']!.render(), isA<RadialGradient>());
    expect(cloudSafeTheme(original).colors.paletteNames, isEmpty);
    expect(
      cloudSafeTheme(original).colors.gradients['hero']!.colors,
      gradient.colors,
    );
  });
  test('invalid gradients, unsupported gradient targets and branding fields are rejected', () {
    for (final bad in [
      {
        'colors': [1],
        'radial': false,
      },
      {
        'colors': [1, -1],
        'radial': false,
      },
      {
        'colors': [1, 2],
        'radial': false,
        'x': 2,
      },
      {
        'colors': [1, 2],
        'radial': false,
        'url': 'https://invalid.test',
      },
    ]) {
      expect(() => InterfaceGradient.fromJson(bad), throwsFormatException);
    }
    final data = BstvThemePackage.defaults().toJson();
    data['colors'] = {
      'gradients': {
        'text': const InterfaceGradient(colors: [0, 1]).toJson(),
      },
    };
    expect(
      () => BstvThemePackage.decode(jsonEncode(data)),
      throwsFormatException,
    );
  });
  test('default swatches resolve their actual component colors', () {
    final theme = ThemeData.dark();
    const colors = InterfaceColors();
    expect(
      colors.current(InterfaceColorRole.background, theme),
      theme.scaffoldBackgroundColor,
    );
    expect(
      colors.current(InterfaceColorRole.text, theme),
      theme.colorScheme.onSurface,
    );
    expect(
      colors.current(InterfaceColorRole.error, theme),
      theme.colorScheme.error,
    );
    expect(
      colors.current(InterfaceColorRole.playerControls, theme),
      Colors.white,
    );
  });
  for (final width in [390.0, 820.0, 1440.0]) {
    testWidgets('color editor actions and categories are usable at $width', (
      tester,
    ) async {
      final h = await Harness.create(tester);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider<LibraryModel>.value(
          value: h.model,
          child: const MaterialApp(home: InterfaceColorsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Apply').hitTestable(), findsOneWidget);
      expect(find.text('Cancel').hitTestable(), findsOneWidget);
      expect(find.byTooltip('Undo color edit').hitTestable(), findsOneWidget);
      expect(find.text('General appearance'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('color-background')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('color-background')));
      await tester.pumpAndSettle();
      expect(find.text('Custom accent color'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'dashboard sources use actual VOD favourites, ratings and imported series',
    (tester) async {
      final h = await Harness.create(tester, withAccount: true, sync: true);
      final series = DashboardInstance(
        id: 'source',
        kind: DashboardKind.movies,
        sort: 'featuredSeries',
      );
      final items = dashboardSourceItems(h.model, series, null)!;
      expect(items.single.name, 'The Show');
      h.db.write(
        (db) => db.execute(
          "UPDATE item SET rating='8.5' WHERE type='movie' AND streamId='10'",
        ),
      );
      final rating = dashboardSourceItems(
        h.model,
        series.copyWith(sort: 'rating'),
        null,
      )!;
      expect(rating.single.name, 'Big Movie');
      expect(
        rating.every((i) => double.tryParse(i.rating ?? '') != null),
        isTrue,
      );
      expect(
        DashboardInstance.fromJson(series.toJson()).sort,
        'featuredSeries',
      );
      expect(
        dashboardSourceItems(
          h.model,
          series.copyWith(sort: 'favoriteMovies'),
          null,
        ),
        isEmpty,
      );
      expect(
        DashboardInstance(
          id: 'landscape',
          kind: DashboardKind.movies,
          displayStyle: 'landscape',
        ).displayStyle,
        'landscape',
      );
    },
  );
}
