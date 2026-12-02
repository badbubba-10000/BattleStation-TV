import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/ui/section_workspace.dart';

void main() {
  for (final size in [const Size(1440, 900), const Size(390, 844)]) {
    testWidgets('Grouped settings keep navigation and draft guards at $size', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      var allow = false;
      var otherBuilt = false;
      await t.pumpWidget(MaterialApp(home: Scaffold(body: SectionWorkspace(
        initialId: 'presets', activeOnly: true,
        groups: const {'Appearance': ['presets', 'backgrounds'], 'System & Updates': ['recovery']},
        beforeSelect: () async => allow,
        sections: [
          WorkspaceSection(id: 'presets', label: 'Presets', icon: const Icon(Icons.palette), description: 'Choose a preset', builder: (_) => const Text('Preset controls')),
          WorkspaceSection(id: 'backgrounds', label: 'Backgrounds', icon: const Icon(Icons.wallpaper), description: 'Choose an image', builder: (_) => const Text('Background controls')),
          WorkspaceSection(id: 'recovery', label: 'Backup & Reset', icon: const Icon(Icons.restore), description: 'Protect data', builder: (_) { otherBuilt = true; return const Text('Recovery controls'); }),
        ],
      ))));
      expect(find.text('Preset controls'), findsOneWidget);
      expect(otherBuilt, isFalse);
      final tab = find.byKey(const ValueKey('workspace-category-backgrounds'));
      await t.ensureVisible(tab);
      await t.tap(tab);
      await t.pumpAndSettle();
      expect(find.text('Preset controls'), findsOneWidget);
      allow = true;
      await t.tap(tab);
      await t.pumpAndSettle();
      expect(find.text('Background controls'), findsOneWidget);
      final group = find.byKey(const ValueKey('workspace-group-System & Updates'));
      await t.ensureVisible(group);
      await t.tap(group);
      await t.pumpAndSettle();
      expect(find.text('Recovery controls'), findsOneWidget);
      expect(find.byKey(const ValueKey('workspace-category-backgrounds')), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}
