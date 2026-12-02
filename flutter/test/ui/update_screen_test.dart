import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iptvmac/core/release_update.dart';
import 'package:iptvmac/app/update_manager.dart';
import '../core/release_update_test.dart' show fixture;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iptvmac/app/device.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/ui/update_screen.dart';
import 'package:iptvmac/ui/demo_session.dart';

import '../app/harness.dart';

void main() {
  testWidgets('TV Demo update displays installed metadata and simulates Select', (
    tester,
  ) async {
    final oldTv = isTelevision;
    isTelevision = true;
    addTearDown(() => isTelevision = oldTv);
    final demo = DemoSession(appVersion: '2.9.0+12');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(tester.view.reset);
    try {
      await tester.pumpWidget(
        ChangeNotifierProvider<LibraryModel>.value(
          value: demo.model,
          child: const MaterialApp(home: UpdateScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Installed: 2.9.0 · Build 12'), findsOneWidget);
      expect(find.textContaining('Demo Mode: update checks are simulated'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(demo.model.updater.lastAttempt, isNotNull);
      expect(demo.model.updater.lastSuccess, isNull);
      expect(find.textContaining('Simulation complete. No GitHub request'), findsOneWidget);
      expect(find.text('Last simulated check: Not checked yet'), findsNothing);
      expect(find.text('Update Now'), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox());
      demo.dispose();
    }
  });

  testWidgets('TV Select activates the update check without touch input', (
    tester,
  ) async {
    final old = isTelevision;
    isTelevision = true;
    addTearDown(() => isTelevision = old);
    final h = await Harness.create(tester, appVersion: '2.4.0+7');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<LibraryModel>.value(
        value: h.model,
        child: const MaterialApp(home: UpdateScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await settle(tester, 4);
    expect(h.model.updater.status, contains('No published compatible'));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    h.model.dispose();
    h.db.close();
  });

  testWidgets('TV manual check focuses visible update action before long notes', (
    tester,
  ) async {
    final oldTv = isTelevision, oldDesktop = isDesktop;
    isTelevision = true;
    isDesktop = false;
    addTearDown(() {
      isTelevision = oldTv;
      isDesktop = oldDesktop;
    });
    final data = fixture(
      identity: UpdateIdentity.current,
      version: '2.9.0',
      build: 12,
      platform: 'android',
    );
    data['body'] = List.filled(100, 'A long release note for the television.').join('\n');
    final requests = <Uri>[];
    final h = await Harness.create(
      tester,
      appVersion: '2.8.0+11',
      updateClient: ReleaseClient(client: MockClient((request) async {
        requests.add(request.url);
        return http.Response(jsonEncode(data), 200);
      })),
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<LibraryModel>.value(
        value: h.model,
        child: const MaterialApp(home: UpdateScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await settle(tester, 4);
    await tester.pumpAndSettle();
    final update = find.widgetWithText(FilledButton, 'Update Now');
    final check = find.widgetWithText(FilledButton, 'Check for Updates');
    expect(h.model.updater.newer, isTrue);
    expect(tester.widget<FilledButton>(update).focusNode!.hasPrimaryFocus, isTrue);
    expect(tester.getCenter(update).dy, inInclusiveRange(0, 720));
    expect(find.textContaining('A long release note'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(check).focusNode!.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(update).focusNode!.hasPrimaryFocus, isTrue);
    expect(requests, [UpdateIdentity.current.endpoint(false)]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    h.model.dispose();
    h.db.close();
  });

  testWidgets('TV changelog scrolls with arrows and closes with Select', (
    tester,
  ) async {
    final oldTv = isTelevision, oldDesktop = isDesktop;
    isTelevision = true;
    isDesktop = false;
    addTearDown(() {
      isTelevision = oldTv;
      isDesktop = oldDesktop;
    });
    final data = fixture(
      identity: UpdateIdentity.current,
      version: '2.9.0',
      build: 12,
      platform: 'android',
    );
    data['body'] = List.filled(100, 'Long television changelog line.').join('\n');
    final h = await Harness.create(
      tester,
      appVersion: '2.8.0+11',
      prefs: {'updates.v2.android.stable.json': jsonEncode(data)},
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<LibraryModel>.value(
        value: h.model,
        child: const MaterialApp(home: UpdateScreen()),
      ),
    );
    await tester.pumpAndSettle();
    // The first action is the check, followed by the four update actions,
    // the GitHub link and the changelog. No touch or mouse is used.
    for (var i = 0; i < 6; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    final scrollable = find.descendant(
      of: dialog, matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(scrollable.first).position;
    expect(position.maxScrollExtent, greaterThan(0));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    final automatic = find.widgetWithText(SwitchListTile, 'Check automatically');
    expect(tester.getCenter(automatic).dy, inInclusiveRange(0, 720));
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(h.model.updater.automatic, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    h.model.dispose();
    h.db.close();
  });

  testWidgets('TV verified update requires explicit installation approval', (
    tester,
  ) async {
    final oldTv = isTelevision, oldDesktop = isDesktop;
    isTelevision = true;
    isDesktop = false;
    addTearDown(() {
      isTelevision = oldTv;
      isDesktop = oldDesktop;
    });
    final data = fixture(
      identity: UpdateIdentity.current,
      version: '2.9.0',
      build: 12,
      platform: 'android',
    );
    final h = await Harness.create(
      tester,
      appVersion: '2.8.0+11',
      prefs: {'updates.v2.android.stable.json': jsonEncode(data)},
    );
    // UI-only ready state; no real APK is downloaded or installed in this test.
    h.model.updater.phase = UpdatePhase.ready;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<LibraryModel>.value(
        value: h.model,
        child: const MaterialApp(home: UpdateScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    final install = find.widgetWithText(FilledButton, 'Install Verified Update');
    expect(tester.widget<FilledButton>(install).focusNode!.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(find.text('Update ready to install'), findsOneWidget);
    expect(find.text('Restart Later'), findsOneWidget);
    expect(find.text('Restart Now'), findsOneWidget);
    // The safe default is Later, so a second Select never approves the install.
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(h.model.updater.phase, UpdatePhase.ready);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    h.model.dispose();
    h.db.close();
  });

  for (final width in [390.0, 1280.0]) {
    testWidgets(
      'update settings are reachable and persistent at width $width',
      (tester) async {
        final h = await Harness.create(tester, appVersion: '2.4.0+7');
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 1100);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ChangeNotifierProvider<LibraryModel>.value(
            value: h.model,
            child: const MaterialApp(home: UpdateScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('About & Updates'), findsOneWidget);
        expect(find.textContaining('2.4.0'), findsOneWidget);
        final automatic = find.widgetWithText(
          SwitchListTile,
          'Check automatically',
        );
        await tester.scrollUntilVisible(
          automatic,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(automatic);
        await tester.pumpAndSettle();
        expect(h.model.updater.automatic, isFalse);
        expect(
          h.model.prefs.updateStorage.getBool('updates.v2.automatic'),
          isFalse,
        );
        final scheduled = find.widgetWithText(
          SwitchListTile,
          'Scheduled update checks',
        );
        await tester.scrollUntilVisible(
          scheduled,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(scheduled);
        await tester.pumpAndSettle();
        expect(h.model.updater.scheduled, isTrue);
        await tester.scrollUntilVisible(
          find.text('Check frequency'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Check frequency'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Check for Updates'),
          -250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Check for Updates'));
        await settle(tester, 4);
        expect(h.model.updater.status, contains('No published compatible'));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        h.model.dispose();
        h.db.close();
      },
    );
  }
}
