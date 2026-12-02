import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/bstv/shell.dart';
import 'package:iptvmac/bstv/navigation_brand.dart';
import 'package:iptvmac/bstv/guided_tour.dart';

import '../app/harness.dart';

void main() {
  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    testWidgets(
      'dashboard shell uses the approved logo and full BSTV title at $size',
      (t) async {
        final h = await Harness.create(t, withAccount: true, sync: true);
        await h.pumpApp(t, size: size);
        await TourService.remember('main');
        Navigator.of(t.element(find.byType(Scaffold).first))
            .push(MaterialPageRoute<void>(builder: (_) => const BstvShell()));
        await t.pumpAndSettle();
        final logo = find.byKey(const Key('bstv-navigation-logo')),
            title = find.byKey(const Key('bstv-navigation-title'));
        expect(logo, findsOneWidget);
        expect(t.widget<Text>(title).data, 'BattleStation TV');
        expect(
          (t.widget<Image>(logo).image as AssetImage).assetName,
          'assets/icon/icon.png',
        );
        expect(t.getCenter(logo).dx, lessThan(t.getCenter(title).dx));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets('Demo and large text keep the approved logo beside the title', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            appBar: AppBar(title: const BstvNavigationBrand(demo: true)),
          ),
        ),
      ),
    );
    expect(find.text('BattleStation TV Demo Mode'), findsOneWidget);
    expect(find.byKey(const Key('bstv-navigation-logo')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
