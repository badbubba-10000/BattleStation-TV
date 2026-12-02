import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/app/recovery_backup.dart';
import 'package:flutter/material.dart';
import 'package:iptvmac/ui/recovery_section.dart';

void main() {
  Future<void> openReset(WidgetTester tester, ValueChanged<bool?> result) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Builder(builder: (context) => TextButton(
        onPressed: () async => result(await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => const FactoryResetConfirmationDialog(),
        )),
        child: const Text('Open reset'),
      ))),
    ));
    await tester.tap(find.text('Open reset'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Permanent factory reset'), findsOneWidget);
  }

  testWidgets('deny reset returns cancellation, not full erase', (tester) async {
    final results = <bool?>[];
    await openReset(tester, results.add);
    await tester.tap(find.text('Deny Reset'));
    await tester.pumpAndSettle();
    expect(results, [null]);
  });

  testWidgets('confirm reset keeps IPTV by default without a code', (tester) async {
    final results = <bool?>[];
    await openReset(tester, results.add);
    await tester.tap(find.text('Confirm Reset'));
    await tester.pumpAndSettle();
    expect(results, [true]);
  });

  testWidgets('confirm reset can explicitly erase IPTV connections', (tester) async {
    final results = <bool?>[];
    await openReset(tester, results.add);
    await tester.ensureVisible(find.byType(SwitchListTile));
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(find.text('All saved IPTV connections will be removed.'), findsOneWidget);
    await tester.tap(find.text('Confirm Reset'));
    await tester.pumpAndSettle();
    expect(results, [false]);
  });
  test('encrypted backup round trip, wrong password and tampering', () async {
    const password = 'a long test password';
    final content = <String, dynamic>{'version': 1, 'value': 'private test data'};
    final bytes = await RecoveryBackup.seal(content, password);
    expect(utf8.decode(bytes), isNot(contains('private test data')));
    expect(await RecoveryBackup.open(bytes, password), content);
    await expectLater(RecoveryBackup.open(bytes, 'wrong password'), throwsA(anything));
    final envelope = jsonDecode(utf8.decode(bytes)) as Map;
    final data = base64Decode(envelope['data'] as String);
    data[0] ^= 1;
    envelope['data'] = base64Encode(data);
    await expectLater(RecoveryBackup.open(Uint8List.fromList(utf8.encode(jsonEncode(envelope))), password), throwsA(anything));
  });
}
