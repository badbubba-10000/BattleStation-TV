import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/ui/demo_search_panel.dart';

void main() {
  testWidgets('offline demo search and session favorites', (tester) async {
    final favorites = <String>{};
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: DemoSearchPanel(
      titles: const [('Midnight Circuit', 'Action'), ('Harbor Lights', 'Drama')],
      favorites: favorites,
    ))));
    await tester.enterText(find.byType(TextField), 'harbor');
    await tester.pumpAndSettle();
    expect(find.text('Midnight Circuit'), findsNothing);
    expect(find.text('Harbor Lights'), findsOneWidget);
    await tester.tap(find.byTooltip('Add favorite'));
    await tester.pumpAndSettle();
    expect(favorites, {'Harbor Lights'});
    await tester.tap(find.byTooltip('Remove favorite'));
    await tester.pumpAndSettle();
    expect(favorites, isEmpty);
  });
}
