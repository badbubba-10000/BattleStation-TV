import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/ui/demo_downloads.dart';

void main() {
  test('simulated downloads support progress, pause, resume, cancel, retry and completion', () {
    final model = DemoDownloads();
    addTearDown(model.dispose);
    model.start('Fictional movie');
    final entry = model.entries.single;
    model.advance(.25);
    expect(entry.progress, .25);
    model.pause(entry);
    model.advance(.25);
    expect(entry.progress, .25);
    model.resume(entry);
    model.advance(.25);
    expect(entry.progress, .5);
    model.cancel(entry);
    expect(entry.state, DemoTransferState.cancelled);
    model.start(entry.title);
    model.advance(1);
    expect(model.entries.single.state, DemoTransferState.done);
  });
  testWidgets(
    'sandbox favorites and viewing simulation are isolated in supplied memory',
    (tester) async {
      final model = DemoDownloads();
      addTearDown(model.dispose);
      final favorites = <String>{}, watching = <String, double>{};
      await tester.pumpWidget(
        MaterialApp(
          home: DemoActivityScreen(
            downloads: model,
            titles: const ['Fictional movie'],
            favorites: favorites,
            watching: watching,
          ),
        ),
      );
      await tester.tap(find.byTooltip('Add demo favorite'));
      await tester.pump();
      expect(favorites, {'Fictional movie'});
      await tester.tap(find.text('Simulate continue watching'));
      await tester.pump();
      expect(watching['Fictional movie'], .35);
      await tester.tap(find.text('Downloads'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simulate: Fictional movie'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(model.entries.single.progress, greaterThan(0));
      await tester.tap(find.text('Pause'));
      await tester.pump();
      expect(model.entries.single.state, DemoTransferState.paused);
      expect(tester.takeException(), isNull);
    },
  );
}
