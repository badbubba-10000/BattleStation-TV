import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/bstv/accent_picker.dart';
import 'package:iptvmac/bstv/interface_colors.dart';
import 'package:iptvmac/bstv/interface_colors_screen.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/bstv/dashboard_model.dart';
import 'package:iptvmac/bstv/cloud_sync_service.dart';

import '../app/harness.dart';

void main() {
  test(
    'individual colors survive layout, editor, interface and cloud round trips',
    () {
      final theme = BstvThemePackage.defaults();
      final colors = InterfaceColors(
        values: {'text': 0xff123456, 'widgetBackground': 0x80123456},
        recent: [0x80123456],
        favorites: [0xffabcdef],
        palettes: [
          {'primary': 0xff123456},
        ],
      );
      final colored = theme.withColors(colors);
      for (final next in [
        colored,
        colored.withEditor(theme.editor),
        colored.withInterface(theme.interface),
        colored.withLayout(
          theme.layoutFor(
            theme.layouts.keys.firstOrNull ?? DashboardDevice.phone,
          ),
        ),
        cloudSafeTheme(colored),
      ]) {
        expect(
          BstvThemePackage.decode(next.encode()).colors.toJson(),
          colors.toJson(),
        );
      }
    },
  );
  test('older schema themes load without overrides and invalid color fields fail atomically', () {
    final old = BstvThemePackage.defaults().toJson()..remove('colors');
    old['version'] = 4;
    expect(BstvThemePackage.decode(jsonEncode(old)).colors.values, isEmpty);
    for (final bad in [
      {
        'values': {'logo': 1},
      },
      {
        'values': {'text': -1},
      },
      {
        'values': {'text': 'red'},
      },
      {'path': 'private'},
      {'recent': List.filled(25, 0)},
      {'palettes': List.filled(13, {})},
    ]) {
      final data = {...old, 'version': 5, 'colors': bad};
      expect(
        () => BstvThemePackage.decode(jsonEncode(data)),
        throwsFormatException,
      );
    }
  });
  test('theme components consume their overrides and opacity is preserved', () {
    const colors = InterfaceColors(
      values: {
        'primary': 0xff123456,
        'background': 0xff112233,
        'card': 0x80112233,
        'progress': 0xffaabbcc,
        'text': 0xffeeffff,
      },
    );
    final theme = colors.apply(ThemeData.dark());
    expect(theme.colorScheme.primary.toARGB32(), 0xff123456);
    expect(theme.scaffoldBackgroundColor.toARGB32(), 0xff112233);
    expect(theme.cardTheme.color!.toARGB32(), 0x80112233);
    expect(theme.progressIndicatorTheme.color!.toARGB32(), 0xffaabbcc);
    expect(theme.textTheme.bodyMedium!.color!.toARGB32(), 0xffeeffff);
    expect(parseAccentHex('#80123456', allowAlpha: true), 0x80123456);
    expect(parseAccentHex('#80123456'), isNull);
  });
  testWidgets('preview and cancel do not change saved appearance', (
    tester,
  ) async {
    final h = await Harness.create(tester);
    final saved = h.model.prefs.bstvTheme.encode();
    await tester.pumpWidget(
      ChangeNotifierProvider<LibraryModel>.value(
        value: h.model,
        child: const MaterialApp(home: InterfaceColorsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('color-background')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('color-background')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'HEX (AARRGGBB or RRGGBB)'),
      '#80123456',
    );
    await tester.tap(find.text('Apply').last);
    await tester.pumpAndSettle();
    expect(h.model.prefs.bstvTheme.encode(), saved);
    expect(find.text('Interface Colors *'), findsOneWidget);
    await tester.tap(find.byTooltip('Undo color edit'));
    await tester.pumpAndSettle();
    expect(find.text('Interface Colors'), findsOneWidget);
    expect(h.model.prefs.bstvTheme.encode(), saved);
  });
}
