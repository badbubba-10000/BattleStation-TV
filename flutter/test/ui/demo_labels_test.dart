import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/ui/demo_pages.dart';
import 'package:iptvmac/ui/demo_session.dart';

void main() {
  testWidgets(
    'Demo Settings renders readable sorting label and visible toggle states',
    (t) async {
      final session = DemoSession(appVersion: '2.12.0+15');
      await session.initialize();
      addTearDown(session.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DemoSettingsPage(session: session)),
        ),
      );
      expect(find.text('Sort favorites A–Z'), findsOneWidget);
      final tile = t.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, 'Sort favorites A–Z'),
      );
      final original = tile.value;
      await t.tap(find.text('Sort favorites A–Z'));
      await t.pump();
      expect(session.model.prefs.favoritesSortAZ, !original);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
