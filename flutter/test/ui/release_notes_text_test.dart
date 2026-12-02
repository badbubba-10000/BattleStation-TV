import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/ui/update_screen.dart';

void main() {
  testWidgets('release notes render headings and bullets', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(
      body: ReleaseNotesText('# Update\n- Fix'),
    )));
    final widget = tester.widget<SelectableText>(find.byType(SelectableText));
    expect(widget.textSpan!.toPlainText(), 'Update\n• Fix\n');
  });
}
