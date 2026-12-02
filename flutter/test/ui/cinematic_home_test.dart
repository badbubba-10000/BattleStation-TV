import 'package:iptvmac/ui/cinematic_hero.dart';
import 'package:iptvmac/bstv/interface_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/app/app.dart';
import 'package:iptvmac/app/prefs.dart';
import 'package:iptvmac/bstv/dashboard_model.dart';
import 'package:iptvmac/bstv/dashboard_sources.dart';
import 'package:iptvmac/bstv/interface_presets.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/ui/home_sections.dart';
import 'package:iptvmac/ui/streaming_hub.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/harness.dart';

void main() {
  testWidgets(
    'section heading activates with keyboard and retains its full label',
    (t) async {
      var activated = false;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeSectionHeading(
              title: 'Recently Added Movies',
              onPressed: () => activated = true,
            ),
          ),
        ),
      );
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
      expect(activated, isTrue);
      expect(find.byTooltip('Recently Added Movies'), findsOneWidget);
      expect(homeSectionDestination('Recently Added Series'), 'Series');
      expect(homeSectionDestination('Continue Watching'), 'Library:continue');
      expect(homeSectionDestination('Watchlist'), 'Library:watchlist');
    },
  );
  test('six existing preset IDs produce different widget structures', () {
    final shapes = <String>{};
    for (final name in [
      'Netflix-inspired',
      'Hulu-inspired',
      'Peacock-inspired',
      'Plex-inspired',
      'Jellyfin-inspired',
      'YouTube-inspired',
    ]) {
      final theme = BstvInterfacePreset.all
          .singleWhere((p) => p.name == name)
          .buildTheme();
      final widgets = theme.layoutFor(DashboardDevice.desktop).widgets;
      shapes.add(
        widgets
            .map((w) => '${w.kind}:${w.width}:${w.height}:${w.displayStyle}')
            .join('|'),
      );
      expect(BstvThemePackage.decode(theme.encode()).encode(), theme.encode());
    }
    expect(shapes.length, 6);
  });
  test(
    'factory cinematic default does not overwrite an existing saved theme',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = await SharedPreferences.getInstance();
      final prefs = AppPrefs(store);
      expect(
        prefs.bstvTheme.encode(),
        BstvInterfacePreset.factoryPreset
            .buildTheme()
            .encode(),
      );
      final old = prefs.bstvTheme.withInterface(
        prefs.bstvTheme.interface.copyWith(presentation: 'classic', radius: 23),
      );
      await prefs.saveBstvTheme(old);
      expect(AppPrefs(store).bstvTheme.encode(), old.encode());
    },
  );
  testWidgets(
    'discovery widget sources roundtrip and no history means no invented recommendations',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      for (final source in ['because', 'watchlist']) {
        final instance = DashboardInstance(
          id: source,
          kind: DashboardKind.movies,
          sort: source,
        );
        expect(DashboardInstance.fromJson(instance.toJson()).sort, source);
        expect(
          dashboardSourceItems(h.model, instance, h.model.account!.id),
          isEmpty,
        );
      }
    },
  );
  for (final width in [390.0, 1280.0]) {
    testWidgets('cinematic home and shelves fit width $width at 250% text', (
      t,
    ) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.model.applyBstvTheme(
        BstvInterfacePreset.all
            .firstWhere((p) => p.name == 'Streaming Hub')
            .buildTheme()
            .withInterface(
              const InterfaceLayout(
                presentation: 'streaming',
                homeRows: true,
                heroPresentation: 'carousel',
              ),
            ),
      );
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 1000);
      t.platformDispatcher.textScaleFactorTestValue = 2.5;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(IptvApp(model: h.model, locale: const Locale('en')));
      await settle(t, 3);
      expect(find.byType(StreamingHome), findsOneWidget);
      final hero = find.byType(CinematicHero);
      final heroCard = find
          .descendant(of: hero, matching: find.byType(Card))
          .first;
      expect(t.getSize(heroCard).width, closeTo(t.getSize(hero).width - 24, 1));
      final shelf = find.byWidgetPredicate(
        (w) => w is HubShelf && w.title.startsWith('Recently Added Movies'),
      );
      await t.scrollUntilVisible(
        shelf,
        300,
        scrollable: find
            .descendant(
              of: find.byType(StreamingHome),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
