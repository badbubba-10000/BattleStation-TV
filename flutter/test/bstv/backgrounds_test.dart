import '../ui/settings_test_navigation.dart';
import 'package:iptvmac/bstv/interface_presets.dart';
import 'package:iptvmac/app/app.dart';
import 'package:iptvmac/ui/theme.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/bstv/background_model.dart';
import 'package:iptvmac/bstv/background_assets.dart';
import 'package:iptvmac/bstv/background_scene.dart';
import 'package:iptvmac/bstv/background_theme_file.dart';
import 'package:iptvmac/bstv/background_editor.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/bstv/identity.dart';
import 'package:iptvmac/ui/settings_screen.dart';

import '../app/harness.dart';
import 'background_samples.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final samples = backgroundSamples();
  testWidgets(
    'section-only and other-device backgrounds preserve the original canvas elsewhere',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);
      final original = h.model.prefs.bstvTheme;
      final expected = original.colors.apply(original.interface.apply(Brand.theme(Brightness.dark, accentOverride: Color(original.accentArgb)))).scaffoldBackgroundColor;
      for (final scope in ['section:movies', 'device:phone']) {
        await h.model.applyBstvTheme(
          original.withBackgrounds(
            BackgroundSet().set(
              scope,
              BackgroundStyle.fromJson({'color': 0xFFFF0000}),
            ),
          ),
        );
        await t.pumpWidget(IptvApp(model: h.model));
        await t.pumpAndSettle();
        expect(
          t
              .widget<ColoredBox>(
                find.byKey(const Key('background-unaffected-canvas')),
              )
              .color,
          expected,
        );
        expect(t.takeException(), isNull);
      }
      await t.pumpWidget(const SizedBox());
    },
  );

  test('factory command center and legacy empty backgrounds round trip with distinct designs', () {
    final factory = BstvThemePackage.defaults();
    expect(factory.backgrounds.scopes['global']?.builtin, 'bstv-command-center');
    expect(BstvThemePackage.decode(factory.encode()).encode(), factory.encode());
    final old = factory.withBackgrounds(const BackgroundSet());
    expect(old.backgrounds.scopes, isEmpty);
    expect(BstvThemePackage.decode(old.encode()).encode(), old.encode());
    for (final navy in [false, true]) {
      final catalog = editionBackgrounds(navy);
      expect(catalog.length, navy ? 12 : 40);
      expect(catalog.map((v) => v.id).toSet().length, catalog.length);
      if (!navy) {
        expect(catalog.singleWhere((v) => v.id == 'bstv-radar').pattern, 2);
      }
    }
    expect(
      old.colors.values['background'],
      BstvThemePackage.defaults().colors.values['background'],
    );
  });
  test('every interface preset selects a distinct locally bundled background', () {
    final catalog = editionBackgrounds(false);
    final ids = <String>{};
    for (final preset in BstvInterfacePreset.all) {
      final style = preset.buildTheme().backgrounds.scopes['global']!;
      expect(ids.add(style.builtin), isTrue);
      expect(catalog.singleWhere((e) => e.id == style.builtin).artAsset, isNotNull);
    }
  });
  test('background transforms and scoped overrides round trip without paths or identity', () {
    final style = BackgroundStyle.builtin('bstv-circuit').copy({
      'brightness': .2,
      'contrast': 1.4,
      'blur': 4.0,
      'opacity': .7,
      'tint': 0xFF216773,
      'tintIntensity': .25,
      'overlay': .5,
      'fit': 'tile',
      'x': -.5,
      'y': .5,
    });
    final set = const BackgroundSet()
        .set('global', style)
        .set('device:phone', style.copy({'kind': 'gradient'}))
        .set('section:movies', style.copy({'kind': 'solid'}));
    expect(set.resolve('phone')!.kind, 'gradient');
    expect(set.resolve('phone', 'movies')!.kind, 'solid');
    final theme = BstvThemePackage.defaults().withBackgrounds(set);
    expect(
      BstvThemePackage.decode(theme.encode()).backgrounds.toJson(),
      set.toJson(),
    );
    expect(theme.encode(), isNot(contains('password')));
    expect(theme.encode(), isNot(contains('logo')));
  });
  test('invalid and executable background metadata are rejected', () {
    for (final v in <Map<String, dynamic>>[
      {'script': 'run'},
      {'blur': 25},
      {'opacity': -1},
      {'contrast': double.nan},
      {'kind': 'video'},
      {'fit': 'execute'},
      {'kind': 'image', 'asset': '../secret.png'},
    ]) {
      expect(() => BackgroundStyle.fromJson(v), throwsFormatException);
    }
    expect(
      () => BackgroundSet.fromJson({'branding': {}}),
      throwsFormatException,
    );
  });
  for (final format in ['png', 'jpg', 'webp']) {
    test(
      'actual $format decoding, content validation and duplicate handling',
      () async {
        final id = await BackgroundAssets.validate(samples[format]!);
        expect(id, endsWith('.$format'));
        final library = BackgroundAssets(null);
        expect(await library.install({id: samples[format]!}), [id]);
        expect(await library.install({id: samples[format]!}), isEmpty);
        expect(await library.list(), [id]);
      },
    );
  }
  test('unsupported, corrupt, oversized and excessive-dimension images fail before storage', () async {
    for (final bytes in [
      Uint8List(20),
      Uint8List(BackgroundAssets.maxBytes + 1),
      samples['tooWide']!,
      Uint8List.fromList([137, 80, 78, 71, ...List.filled(20, 0)]),
    ]) {
      await expectLater(
        BackgroundAssets.validate(bytes),
        throwsFormatException,
      );
    }
  });
  test('image background becomes independent solid color without retaining an unused asset', () async {
    final id = await BackgroundAssets.validate(samples['png']!);
    final image = BackgroundStyle.fromJson({'kind': 'image', 'asset': id});
    expect(image.copy({'kind': 'solid'}).asset, isNull);
  });
  test('portable theme assets validate and install atomically, with rollback on application failure', () async {
    final id = await BackgroundAssets.validate(samples['png']!);
    final source = BackgroundAssets(null);
    await source.install({id: samples['png']!});
    final theme = BstvThemePackage.defaults().withBackgrounds(
      const BackgroundSet().set(
        'global',
        BackgroundStyle.fromJson({'kind': 'image', 'asset': id}),
      ),
    );
    final bytes = await BackgroundThemeFile.export(theme, source);
    final prepared = await BackgroundThemeFile.prepare(bytes);
    final target = BackgroundAssets(null);
    await expectLater(
      prepared.commit<void>(
        target,
        (_) async => throw StateError('save rejected'),
      ),
      throwsStateError,
    );
    expect(await target.list(), isEmpty);
    await prepared.commit<void>(target, (value) async {
      expect(value.backgrounds.assets, {id});
    });
    expect(await target.read(id), samples['png']);
    final raw = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    raw['assets'] = {'../private.png': base64Encode(samples['png']!)};
    await expectLater(
      BackgroundThemeFile.prepare(utf8.encode(jsonEncode(raw))),
      throwsFormatException,
    );
    raw['assets'] = {id: base64Encode(samples['jpg']!)};
    await expectLater(
      BackgroundThemeFile.prepare(utf8.encode(jsonEncode(raw))),
      throwsFormatException,
    );
  });
  test('disk library uses verified private filenames and removes only its own failed import', () async {
    final dir = Directory.systemTemp.createTempSync('background-library-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final library = BackgroundAssets(dir);
    final id = await BackgroundAssets.validate(samples['webp']!);
    final made = await library.install({id: samples['webp']!});
    expect(await library.read(id), samples['webp']);
    expect(dir.listSync().whereType<File>().length, 1);
    await library.rollback(made);
    expect(dir.listSync(), isEmpty);
    expect(await library.read(id), isNull);
  });
  testWidgets('missing image fallback and every fit/adjustment render safely', (
    t,
  ) async {
    final id = '${'a' * 64}.png';
    for (final fit in ['fill', 'fit', 'stretch', 'center', 'tile']) {
      final style = BackgroundStyle.fromJson({
        'kind': 'image',
        'asset': id,
        'fit': fit,
        'blur': 2.0,
        'brightness': .1,
        'contrast': 1.2,
        'opacity': .8,
      });
      await t.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 600,
            height: 400,
            child: BackgroundScene(style: style, load: (_) async => null),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
  });
  for (final size in [
    const Size(390, 844),
    const Size(820, 900),
    const Size(1440, 900),
    const Size(800, 390),
  ]) {
    testWidgets(
      'real background editor preview/cancel/apply stays in Settings at $size',
      (t) async {
        final h = await Harness.create(t, withAccount: true, sync: true);
        await h.pumpApp(t, size: size, textScale: size.height == 390 ? 2 : 1);
        Navigator.of(t.element(find.byType(Scaffold).first)).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                const SettingsScreen(initialCategory: 'backgrounds'),
          ),
        );
        await settle(t, 3);
        await t.pumpAndSettle();
        expect(find.byType(BackgroundEditor), findsOneWidget);
        final saved = h.model.prefs.bstvTheme.encode();
        final name = editionBackgrounds(BstvIdentity.name == 'GET ETV')
            .first
            .name;
        final tile = find.widgetWithText(OutlinedButton, name);
        if (tile.evaluate().isEmpty) {
          await t.scrollUntilVisible(tile, 250,
            scrollable: find.descendant(of: find.byType(BackgroundEditor), matching: find.byType(Scrollable)).first);
        }
        await revealSetting(t, tile);
        await t.pumpAndSettle();
        await t.tap(tile);
        await t.pumpAndSettle();
        expect(h.model.prefs.bstvTheme.encode(), saved);
        final cancel = find.text('Cancel changes');
        if (cancel.evaluate().isEmpty) {
          await t.scrollUntilVisible(cancel, -250,
            scrollable: find.descendant(of: find.byType(BackgroundEditor), matching: find.byType(Scrollable)).first);
        }
        await revealSetting(t, cancel);
        await t.pumpAndSettle();
        await t.tap(cancel);
        await t.pumpAndSettle();
        expect(h.model.prefs.bstvTheme.encode(), saved);
        if (tile.evaluate().isEmpty) {
          await t.scrollUntilVisible(tile, 250,
            scrollable: find.descendant(of: find.byType(BackgroundEditor), matching: find.byType(Scrollable)).first);
        }
        await revealSetting(t, tile);
        await t.pumpAndSettle();
        await t.tap(tile);
        await t.pumpAndSettle();
        final apply = find.byKey(const Key('background-apply'));
        if (apply.evaluate().isEmpty) {
          await t.scrollUntilVisible(apply, -250,
            scrollable: find.descendant(of: find.byType(BackgroundEditor), matching: find.byType(Scrollable)).first);
        }
        await revealSetting(t, apply);
        await t.pumpAndSettle();
        await t.tap(apply);
        await settle(t, 3);
        await t.pumpAndSettle();
        expect(
          h.model.prefs.bstvTheme.backgrounds.scopes['global']!.kind,
          'builtin',
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}
