import 'settings_test_navigation.dart';
import 'package:iptvmac/app/app.dart';
import 'package:iptvmac/ui/demo_preview_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/app/prefs.dart';
import 'package:iptvmac/bstv/customize_screen.dart';
import 'package:iptvmac/bstv/dashboard_model.dart';
import 'package:iptvmac/bstv/interface_presets.dart';
import 'package:iptvmac/bstv/premium_appearance.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/ui/demo_session.dart';
import 'package:iptvmac/ui/streaming_hub.dart';
import 'package:iptvmac/ui/theme.dart';

import '../app/harness.dart';

void main() {
  tearDown(() {
    isDesktop = false;
    isTelevision = false;
    detectedLayoutProfile = null;
  });

  test('fresh normal and Demo preferences use the actual Cinematic preset on every device', () async {
    final cinematic = BstvInterfacePreset.factoryPreset
        .buildTheme();
    SharedPreferences.setMockInitialValues({});
    final prefs = AppPrefs(await SharedPreferences.getInstance());
    final demo = DemoSession();
    expect(prefs.bstvTheme.encode(), cinematic.encode());
    expect(demo.model.prefs.bstvTheme.encode(), cinematic.encode());
    for (final device in DeviceLayoutProfile.values) {
      await prefs.saveLayoutOverride(device);
      expect(prefs.bstvTheme.encode(), cinematic.encode());
    }
    expect(cinematic.layoutFor(DashboardDevice.phone).canvasWidth, 400);
    expect(cinematic.layoutFor(DashboardDevice.tablet).canvasWidth, 800);
    expect(cinematic.layoutFor(DashboardDevice.desktop).canvasWidth, 1200);
    demo.dispose();
  });

  test('appearance reset preserves layout and unrelated preferences, full reset matches Cinematic', () async {
    SharedPreferences.setMockInitialValues({
      'playlist': 'synthetic-account',
      'unrelated': 'retained',
    });
    final storage = await SharedPreferences.getInstance(),
        prefs = AppPrefs(await SharedPreferences.getInstance());
    final original = BstvInterfacePreset.all
        .firstWhere((p) => p.name == 'Hulu-inspired')
        .buildTheme();
    await prefs.saveBstvTheme(original);
    await prefs.migrateAppearanceProfiles();
    expect(AppPrefs(storage).bstvTheme.encode(), original.encode());
    final reset = resetFactoryAppearance(original);
    expect(reset.accentArgb, BstvThemePackage.defaults().accentArgb);
    expect(
      reset.layouts.map((k, v) => MapEntry(k, v.toJson())),
      original.layouts.map((k, v) => MapEntry(k, v.toJson())),
    );
    expect(reset.interface.navigation, original.interface.navigation);
    await prefs.saveBstvTheme(reset);
    await prefs.saveBstvTheme(BstvThemePackage.defaults());
    expect(storage.getString('playlist'), 'synthetic-account');
    expect(storage.getString('unrelated'), 'retained');
    expect(prefs.previousInterface!.encode(), reset.encode());
  });

  for (final width in [64.0, 94.0, 180.0]) {
    testWidgets(
      'compact labels retain full semantics and keyboard activation at width $width and 250% text',
      (t) async {
        final semantics = t.ensureSemantics();

        var taps = 0;
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2.5)),
                child: SizedBox(
                  width: width,
                  child: ListView(
                    children: [
                      HubNavigationButton(
                        label: 'Downloads',
                        icon: Icons.download,
                        selected: true,
                        onPressed: () => taps++,
                      ),
                      HubNavigationButton(
                        label: 'Cloud Sync',
                        icon: Icons.cloud,
                        selected: false,
                        onPressed: () {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.byTooltip('Downloads'), findsOneWidget);
        expect(find.bySemanticsLabel('Downloads'), findsWidgets);
        final visualLabel = find.text('Downloads');
        if (visualLabel.evaluate().isNotEmpty) {
          final label = t.widget<Text>(visualLabel);
          expect(label.maxLines, 1);
          expect(label.softWrap, isFalse);
          expect(label.textScaler, isNull);
          expect(t.getSize(visualLabel).width, lessThanOrEqualTo(width));
        } else {
          expect(find.byIcon(Icons.download), findsOneWidget);
        }
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pump();
        expect(taps, 1);
        semantics.dispose();
        expect(t.takeException(), isNull);
      },
    );
  }

  for (final width in [390.0, 1000.0, 1280.0]) {
    for (final demo in [false, true]) {
      testWidgets('fresh Cinematic renders at $width with 250% text; Demo=$demo', (t) async {
        final h = await Harness.create(t, withAccount: true, sync: true);
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = Size(width, 1000);
        t.platformDispatcher.textScaleFactorTestValue = 2.5;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await t.pumpWidget(demo ? MaterialApp(home: DemoPreviewScreen(previewTheme: BstvThemePackage.defaults())) : IptvApp(model: h.model));
        await settle(t, 4);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(find.byType(Scaffold), findsWidgets);
        await t.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets(
    'real preset success expires with Undo while banners reserve body and navigation space',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1280, 1100);
      addTearDown(t.view.reset);
      final messenger = GlobalKey<ScaffoldMessengerState>();
      await t.pumpWidget(
        ChangeNotifierProvider<LibraryModel>.value(
          value: h.model,
          child: MaterialApp(
            scaffoldMessengerKey: messenger,
            theme: Brand.theme(Brightness.dark),
            home: Scaffold(
              body: Column(
                children: [
                  const Expanded(
                    child: BstvCustomizeScreen(
                      initialCategory: 'Interface Presets',
                    ),
                  ),
                  TextButton(
                    onPressed: () {},
                    child: const Text('Bottom body control'),
                  ),
                ],
              ),
              bottomNavigationBar: TextButton(
                onPressed: () {},
                child: const Text('Bottom navigation control'),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Presets').first);
      await t.pumpAndSettle();
      expect(find.textContaining('Factory default'), findsWidgets);
      await revealSetting(t, find.text('Apply Preset'));
      await t.tap(find.text('Apply Preset'));
      await t.pumpAndSettle();
      await t.tap(find.text('Apply preset'));
      await settle(t, 3);
      await t.pumpAndSettle();
      expect(find.text('Undo'), findsOneWidget);
      expect(find.text('Dismiss'), findsOneWidget);
      final rect = t.getRect(find.byType(MaterialBanner));
      expect(
        rect.overlaps(t.getRect(find.text('Bottom body control'))),
        isFalse,
      );
      expect(
        rect.overlaps(t.getRect(find.text('Bottom navigation control'))),
        isFalse,
      );
      await t.pump(const Duration(seconds: 9));
      await t.pumpAndSettle();
      expect(find.byType(MaterialBanner), findsNothing);
      messenger.currentState!.showSnackBar(
        SnackBar(
          content: const Text('Important warning'),
          persist: true,
          action: SnackBarAction(label: 'Review', onPressed: () {}),
        ),
      );
      await t.pumpAndSettle();
      await t.pump(const Duration(seconds: 30));
      expect(find.text('Important warning'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
