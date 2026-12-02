import 'package:iptvmac/app/device.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/ui/section_workspace.dart';

void main() {
  testWidgets('TV category must be selected before entering its panel', (tester) async {
    isTelevision = true;
    addTearDown(() => isTelevision = false);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 720);
    addTearDown(tester.view.reset);
    final first = FocusNode();
    final second = FocusNode();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SectionWorkspace(
      activeOnly: true,
      sections: [
        WorkspaceSection(id: 'one', label: 'One', icon: const Icon(Icons.settings),
          description: 'One', builder: (_) => TextButton(focusNode: first, onPressed: () {}, child: const Text('First control'))),
        WorkspaceSection(id: 'two', label: 'Two', icon: const Icon(Icons.settings),
          description: 'Two', builder: (_) => TextButton(focusNode: second, onPressed: () {}, child: const Text('Second control'))),
      ],
    ))));
    final tile = tester.widget<ListTile>(find.byKey(const Key('workspace-category-two')));
    tile.focusNode!.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(tile.focusNode!.hasPrimaryFocus, isTrue);
    expect(first.hasFocus, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(second.hasFocus, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'action category opens shell destination without pushing a route',
    (tester) async {
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SectionWorkspace(
              sections: [
                WorkspaceSection(
                  id: 'general',
                  label: 'General',
                  icon: const Icon(Icons.settings),
                  description: 'General settings',
                  builder: (_) => const Text('General content'),
                ),
                WorkspaceSection(
                  id: 'appearance',
                  label: 'Appearance & Density',
                  icon: const Icon(Icons.palette_outlined),
                  description: 'Appearance',
                  builder: (_) => const Text('Fallback content'),
                  onSelected: () {
                    opened = true;
                  },
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('workspace-category-appearance')));
      await tester.pumpAndSettle();
      expect(opened, isTrue);
      expect(find.text('Fallback content'), findsNothing);
      expect(find.text('General content'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  for (final size in [const Size(1100, 720), const Size(390, 844)]) {
    testWidgets('secondary navigation works at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      var secondBuilt = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SectionWorkspace(
              sections: [
                WorkspaceSection(
                  id: 'one',
                  label: 'First',
                  icon: const Icon(Icons.settings),
                  description: 'First settings category',
                  builder: (_) => const Center(child: Text('First content')),
                ),
                WorkspaceSection(
                  id: 'two',
                  label: 'Second',
                  icon: const Icon(Icons.palette_outlined),
                  description: 'Second settings category',
                  builder: (_) {
                    secondBuilt = true;
                    return const Center(child: Text('Second content'));
                  },
                ),
              ],
            ),
          ),
        ),
      );
      expect(secondBuilt, isFalse);
      expect(find.text('First content'), findsOneWidget);
      expect(find.text('Second content'), findsNothing);
      final second = find.byKey(const Key('workspace-category-two'));
      await tester.ensureVisible(second);
      await tester.tap(second);
      await tester.pumpAndSettle();
      expect(secondBuilt, isTrue);
      expect(find.text('Second content'), findsOneWidget);
      expect(find.text('First content'), findsNothing);
      expect(find.byKey(const Key('workspace-heading')), findsOneWidget);
      final first = find.byKey(const Key('workspace-category-one'));
      await tester.ensureVisible(first);
      await tester.tap(first);
      await tester.pumpAndSettle();
      expect(find.text('First content'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'long workspace descriptions stay reachable in a short large-text panel',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Center(
                child: SizedBox(
                  width: 344,
                  height: 178,
                  child: SectionWorkspace(
                    activeOnly: true,
                    sections: [
                      WorkspaceSection(
                        id: 'long',
                        label: 'A long settings category',
                        icon: const Icon(Icons.settings),
                        description: 'Long explanatory workspace text ' * 20,
                        builder: (_) => ListView(
                          children: const [
                            Text('Actual content remains reachable'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Actual content remains reachable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
