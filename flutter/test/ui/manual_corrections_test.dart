import 'settings_test_navigation.dart';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/core/models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iptvmac/app/prefs.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/bstv/customization_profiles.dart';
import 'package:iptvmac/bstv/interface_colors.dart';
import 'package:iptvmac/bstv/interface_presets.dart';
import 'package:iptvmac/bstv/premium_appearance.dart';
import 'package:iptvmac/ui/theme.dart';
import 'package:iptvmac/ui/settings_screen.dart';
import 'package:iptvmac/ui/downloads_screen.dart';
import 'package:iptvmac/ui/demo_session.dart';
import 'package:iptvmac/ui/download_settings.dart';
import 'package:iptvmac/downloads/downloads_model.dart';
import 'package:iptvmac/downloads/library_downloads.dart';

import '../app/harness.dart';
import '../downloads/fake_download_engine.dart';

double contrast(Color a, Color b) =>
    (math.max(a.computeLuminance(), b.computeLuminance()) + .05) /
    (math.min(a.computeLuminance(), b.computeLuminance()) + .05);

void main() {
  tearDown(() {
    isTelevision = false;
    isDesktop = false;
  });
  final factoryBackground =
      BstvThemePackage.defaults().colors.values['background'];
  test('fresh preferences and isolated Demo start with the edition factory palette', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = AppPrefs(await SharedPreferences.getInstance());
    expect(prefs.bstvTheme.colors.values['background'], factoryBackground);
    expect(prefs.bstvTheme.accentArgb, BstvThemePackage.defaultAccent);
    final demo = DemoSession();
    await demo.initialize();
    expect(
      demo.model.prefs.bstvTheme.colors.values['background'],
      factoryBackground,
    );
    demo.dispose();
  });
  test('legacy appearance and serialized theme remain unchanged without migration writes', () async {
    SharedPreferences.setMockInitialValues({'appearance': 'light'});
    var store = await SharedPreferences.getInstance();
    final legacy = AppPrefs(store).bstvTheme;
    expect(legacy.appearance, 'light');
    expect(legacy.accentArgb, BstvThemePackage.legacyAccent);
    expect(legacy.colors.values, isEmpty);
    final saved = legacy
        .withColors(const InterfaceColors(values: {'background': 0xFF112233}))
        .encode();
    SharedPreferences.setMockInitialValues({'bstv.appearanceTheme.v1': saved});
    store = await SharedPreferences.getInstance();
    expect(AppPrefs(store).bstvTheme.encode(), saved);
    expect(store.getString('bstv.appearanceTheme.v1'), saved);
    expect(store.containsKey('bstv.profiles.v1'), isFalse);
  });
  test('saved profiles survive and appearance reset preserves layouts and other profiles', () async {
    final factory = BstvThemePackage.defaults();
    final custom = factory.withColors(
      const InterfaceColors(values: {'background': 0xFF223344}),
    );
    final pool = CustomizationProfiles(
      activeId: 'mine',
      defaultId: 'default',
      profiles: [
        CustomizationProfile(id: 'default', name: 'Default', theme: factory),
        CustomizationProfile(id: 'mine', name: 'Custom', theme: custom),
      ],
    );
    SharedPreferences.setMockInitialValues({'bstv.profiles.v1': pool.encode()});
    final store = await SharedPreferences.getInstance(),
        prefs = AppPrefs(await SharedPreferences.getInstance());
    expect(prefs.customizationProfiles.encode(), pool.encode());
    final next = resetFactoryAppearance(custom);
    expect(next.colors.toJson(), factory.colors.toJson());
    expect(next.layouts, custom.layouts);
    expect(next.editor.toJson(), custom.editor.toJson());
    expect(next.interface.navigation, custom.interface.navigation);
    await prefs.saveBstvTheme(next);
    final restarted = AppPrefs(store);
    expect(
      restarted.customizationProfiles.profiles.first.theme.encode(),
      factory.encode(),
    );
    expect(restarted.bstvTheme.colors.values['background'], factoryBackground);
  });
  test('all selectable presets and extreme custom switch accents retain contrast in every state', () {
    for (final b in Brightness.values) {
      final base = Brand.theme(b);
      final themes = [
        base,
        Brand.theme(b, high: true),
        const InterfaceColors(
          values: {
            'surface': 0x00000000,
            'background': 0x00000000,
            'primary': 0x00000000,
            'switchColor': 0x00000000,
          },
        ).apply(base),
        for (final p in BstvInterfacePreset.all)
          p.buildTheme().colors.apply(p.buildTheme().interface.apply(base)),
        for (final value in [
          0xFFFFFFFF,
          0xFF000000,
          0xFF00D9EE,
          0x00000000,
          0xFF808080,
        ])
          InterfaceColors(values: {'switchColor': value, 'primary': value})
              .apply(base),
      ];
      for (final theme in themes) {
        for (final selected in [false, true]) {
          for (final disabled in [false, true]) {
            final states = <WidgetState>{
              if (selected) WidgetState.selected,
              if (disabled) WidgetState.disabled,
            };
            final s = theme.switchTheme;
            expect(s.trackColor!.resolve(states)!.a, 1);
            expect(
              contrast(
                s.thumbColor!.resolve(states)!,
                s.trackColor!.resolve(states)!,
              ),
              greaterThanOrEqualTo(3),
            );
            expect(
              s.thumbColor!.resolve(states),
              isNot(s.trackColor!.resolve(states)),
            );
          }
        }
        for (final state in [
          WidgetState.hovered,
          WidgetState.pressed,
          WidgetState.focused,
        ]) {
          expect(
            theme.switchTheme.overlayColor!.resolve({state})!.a,
            greaterThan(0),
          );
        }
        expect(
          theme.switchTheme.trackOutlineWidth!.resolve({WidgetState.focused}),
          greaterThan(1),
        );
        expect(
          theme.switchTheme.overlayColor!.resolve({
            WidgetState.disabled,
            WidgetState.focused,
          })!.a,
          0,
        );
      }
    }
    const colors = InterfaceColors(values: {'switchColor': 0xFFFFFFFF});
    colors.apply(Brand.theme(Brightness.dark));
    expect(colors.values['switchColor'], 0xFFFFFFFF);
  });
  testWidgets(
    'real switch moves its thumb left/right and supports keyboard focus and unavailable state',
    (t) async {
      var enabled = false;
      final boundary = GlobalKey();
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: Brand.theme(Brightness.dark),
          home: StatefulBuilder(
            builder: (_, setState) => Scaffold(
              body: Center(
                child: RepaintBoundary(
                  key: boundary,
                  child: Switch(
                    key: const Key('actual-switch'),
                    focusNode: focus,
                    value: enabled,
                    onChanged: (v) => setState(() => enabled = v),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      Future<double> thumbX() async => (await t.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final bytes = data!.buffer.asUint8List();
        var sum = 0.0;
        var count = 0;
        for (var y = 0; y < image.height; y++) {
          for (var x = 0; x < image.width; x++) {
            final i = (y * image.width + x) * 4;
            if (bytes[i] > 210 &&
                bytes[i + 1] > 210 &&
                bytes[i + 2] > 210 &&
                bytes[i + 3] > 200) {
              sum += x;
              count++;
            }
          }
        }
        final width = image.width;
        image.dispose();
        expect(count, greaterThan(0));
        return sum / count / width;
      }))!;
      expect(await thumbX(), lessThan(.5));
      focus.requestFocus();
      await t.pumpAndSettle();
      expect(focus.hasFocus, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pumpAndSettle();
      expect(enabled, isTrue);
      expect(await thumbX(), greaterThan(.5));
      await t.pumpWidget(
        MaterialApp(
          theme: Brand.theme(Brightness.dark),
          home: Scaffold(
            body: Switch(
              key: const Key('actual-switch'),
              value: enabled,
              onChanged: null,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('actual-switch')));
      await t.pumpAndSettle();
      expect(enabled, isTrue);
    },
  );
  for (final tv in [false, true]) {
    testWidgets(
      'Settings Downloads stays contained with working Back and real progress; tv=$tv',
      (t) async {
        isTelevision = tv;
        final h = await Harness.create(t, withAccount: true, sync: true);
        final dir = Directory.systemTemp.createTempSync('settings-downloads-');
        addTearDown(() => dir.deleteSync(recursive: true));
        final engine = FakeDownloadEngine();
        final d = DownloadsModel(
          engine: engine,
          store: File('${dir.path}/downloads.json'),
          dir: dir.path,
          resolveUrl: h.model.downloadUrl,
        );
        addTearDown(d.dispose);
        await t.runAsync(d.load);
        final movie = Item.all(h.model.db.raw)
            .firstWhere((i) => i.type.name == 'movie');
        await t.runAsync(() => h.model.downloadMovie(d, movie));
        await h.pumpApp(t, size: const Size(1600, 1000), downloads: d);
        Navigator.of(t.element(find.byType(Scaffold).first)).push(
          MaterialPageRoute<void>(
            builder: (_) => const SettingsScreen(initialCategory: 'storage'),
          ),
        );
        await settle(t, 3);
        await t.pumpAndSettle();
        final route = ModalRoute.of(
          t.element(find.byType(SettingsScreen).first),
        );
        final open = find.byKey(const Key('downloads-tile'));
        await t.ensureVisible(open);
        await t.pumpAndSettle();
        await t.tap(open);
        await settle(t, 3);
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('workspace-category-storage')).hitTestable(),
          findsOneWidget,
        );
        expect(find.byType(DownloadsScreen), findsOneWidget);
        final manager = ModalRoute.of(t.element(find.byType(DownloadsScreen)));
        expect(manager!.navigator, isNot(route!.navigator));
        expect(find.textContaining(dir.path), findsWidgets);
        expect(find.textContaining('Android/data/'), findsNothing);
        engine.progress(d.entries.first.id, 50, 100);
        await settle(t, 2);
        expect(d.entries.first.bytes, 50);
        expect(find.byType(LinearProgressIndicator), findsWidgets);
        if (tv) {
          await t.binding.handlePopRoute();
        } else {
          await t.tap(find.byKey(const Key('settings-downloads-back')));
        }
        await t.pumpAndSettle();
        expect(find.byKey(const Key('downloads-tile')), findsOneWidget);
        expect(d.entries.first.bytes, 50);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  for (final size in [
    const Size(390, 844),
    const Size(820, 900),
    const Size(1600, 1000),
    const Size(800, 390),
  ]) {
    testWidgets('Downloads settings remains bounded and responsive at $size', (
      t,
    ) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t, size: size, textScale: size.height == 390 ? 2 : 1);
      Navigator.of(t.element(find.byType(Scaffold).first)).push(
        MaterialPageRoute<void>(
          builder: (_) => const SettingsScreen(initialCategory: 'storage'),
        ),
      );
      await settle(t, 3);
      await t.pumpAndSettle();
      expect(find.byType(DownloadSettings), findsOneWidget);
      final preference = find.byKey(const Key('downloads-newest-first'));
      await revealSetting(t, preference);
      await t.tap(preference);
      await settle(t, 2);
      expect(h.model.prefs.downloadsNewestFirst, isFalse);
      expect(
        AppPrefs(await SharedPreferences.getInstance()).downloadsNewestFirst,
        isFalse,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
  testWidgets(
    'explicit Reset Appearance restores factory colors in the active profile',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      final custom = h.model.prefs.bstvTheme.withColors(
        const InterfaceColors(values: {'background': 0xFF223344}),
      );
      await h.model.applyBstvTheme(custom);
      await h.pumpApp(t, size: const Size(1440, 900));
      Navigator.of(t.element(find.byType(Scaffold).first)).push(
        MaterialPageRoute<void>(
          builder: (_) => const SettingsScreen(initialCategory: 'appearance'),
        ),
      );
      await settle(t, 3);
      await t.pumpAndSettle();
      final reset = find.byKey(const Key('reset-factory-appearance'));
      await t.ensureVisible(reset);
      await t.pumpAndSettle();
      await t.tap(reset);
      await t.pumpAndSettle();
      await t.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Reset Appearance'),
            )
            .last,
      );
      await settle(t, 3);
      await t.pumpAndSettle();
      expect(
        h.model.prefs.bstvTheme.colors.values['background'],
        factoryBackground,
      );
      expect(
        h.model.prefs.bstvTheme.layouts.map((k, v) => MapEntry(k, v.toJson())),
        custom.layouts.map((k, v) => MapEntry(k, v.toJson())),
      );
      expect(
        h.model.prefs.previousInterface!.colors.values['background'],
        0xFF223344,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
