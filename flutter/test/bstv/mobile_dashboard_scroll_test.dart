import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/app/app.dart';
import 'package:iptvmac/bstv/dashboard.dart';

import '../app/harness.dart';

void main() {
  for (final width in [390.0, 820.0]) {
    testWidgets(
      'dashboard at $width uses one vertical flow without changing saved positions',
      (tester) async {
        final h = await Harness.create(tester, withAccount: true, sync: true);
        // Exercise the supported classic dashboard explicitly; adaptive phones
        // use the streaming home, covered by phase2_screens_test.
        await h.model.applyBstvTheme(
          h.model.prefs.bstvTheme.withInterface(
            h.model.prefs.bstvTheme.interface.copyWith(presentation: 'classic'),
          ),
        );
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 900);
        addTearDown(tester.view.reset);
        final saved = h.model.prefs.bstvTheme.encode();
        await tester.pumpWidget(IptvApp(model: h.model));
        await tester.pumpAndSettle();
        final dashboard = find.byType(BstvDashboard);
        expect(dashboard, findsOneWidget);
        expect(
          find.descendant(
            of: dashboard,
            matching: find.byType(DashboardCanvas),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: dashboard,
            matching: find.byType(SingleChildScrollView),
          ),
          findsNothing,
        );
        final scroll = find.descendant(
          of: dashboard,
          matching: find.byWidgetPredicate(
            (w) => w is ListView && w.scrollDirection == Axis.vertical,
          ),
        );
        expect(scroll, findsOneWidget);
        await tester.drag(scroll, const Offset(0, -500));
        await tester.pumpAndSettle();
        expect(
          Scrollable.of(
            tester.element(
              find
                  .descendant(of: scroll, matching: find.byType(DashboardPanel))
                  .first,
            ),
          ).position.pixels,
          greaterThan(0),
        );
        expect(h.model.prefs.bstvTheme.encode(), saved);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
