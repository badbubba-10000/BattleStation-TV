import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/ui/settings_group.dart';

void main() {
  for (final width in [390.0, 1100.0]) {
    testWidgets('settings groups adapt and maintain clearance at $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.reset);
      const first = Key('first-control');
      const second = Key('second-control');
      const group = Key('other-group');
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body:
        SingleChildScrollView(child: SettingsGroupGrid(children: [
          SettingsGroup(title: 'Display', children: [
            TextField(key: first, decoration: InputDecoration(labelText: 'First')),
            TextField(key: second, decoration: InputDecoration(labelText: 'Second')),
          ]),
          SettingsGroup(key: group, title: 'Other', children: [Text('Other control')]),
        ])),
      )));
      final a = tester.getRect(find.byKey(first));
      final b = tester.getRect(find.byKey(second));
      final c = tester.getRect(find.byKey(group));
      expect(b.top - a.bottom, greaterThanOrEqualTo(16));
      if (width > 900) {
        expect(c.left, greaterThan(a.right));
      } else {
        expect(c.top, greaterThan(b.bottom));
      }
      expect(tester.takeException(), isNull);
    });
  }
}
