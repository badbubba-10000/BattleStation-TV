import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const settingsGroups = <String, String>{
  'sources': 'Accounts & Sync',
  'recovery': 'System & Updates',
  'general': 'Playback',
  'themes': 'Appearance',
  'colors': 'Appearance',
  'library': 'Content & Media',
  'storage': 'Data & Storage',
  'help': 'Help & Support',
};

Future<void> revealSetting(WidgetTester t, Finder target) async {
  expect(target, findsOneWidget);
  await Scrollable.ensureVisible(t.element(target), alignment: .5);
  await t.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
}

Future<void> openSettingsTab(WidgetTester t, String id) async {
  final tab = find.byKey(ValueKey('workspace-category-$id'));
  if (tab.evaluate().isEmpty) {
    final group = find.byKey(ValueKey('workspace-group-${settingsGroups[id]}'));
    await revealSetting(t, group);
    await t.tap(group);
    await t.pumpAndSettle();
  }
  await revealSetting(t, tab);
  await t.tap(tab);
  await t.pumpAndSettle();
  expect(find.byKey(ValueKey('workspace-panel-$id')), findsOneWidget);
}
