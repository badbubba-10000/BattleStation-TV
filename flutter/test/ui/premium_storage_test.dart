import 'package:iptvmac/downloads/library_downloads.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/bstv/development_appearance.dart';
import 'package:iptvmac/bstv/identity.dart';
import 'package:iptvmac/downloads/download_storage.dart';
import 'package:iptvmac/downloads/downloads_model.dart';
import 'package:iptvmac/ui/settings_screen.dart';
import 'package:iptvmac/ui/demo_session.dart';

import '../app/harness.dart';
import '../downloads/fake_download_engine.dart';

void main() {
  for (final size in [
    const Size(390, 844),
    const Size(820, 900),
    const Size(1600, 1000),
    const Size(800, 390),
  ]) {
    testWidgets('real destination cards wrap long paths at $size', (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.pumpApp(t, size: size, textScale: size.height == 390 ? 2 : 1);
      final dir = Directory.systemTemp.createTempSync('premium-storage-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final storage =
          DownloadStorage(
              config: File('${dir.path}/storage.json'),
              internal: dir.path,
            )
            ..movies = '${dir.path}/${'LongMovieFolder/' * 12}'
            ..series = '${dir.path}/${'LongSeriesFolder/' * 12}';
      final downloads = DownloadsModel(
        engine: FakeDownloadEngine(),
        store: File('${dir.path}/downloads.json'),
        dir: dir.path,
        storage: storage,
        resolveUrl: h.model.downloadUrl,
      );
      addTearDown(downloads.dispose);
      await t.runAsync(downloads.load);
      Navigator.of(t.element(find.byType(Scaffold).first)).push(
        MaterialPageRoute<void>(
          builder: (_) => ChangeNotifierProvider<DownloadsModel>.value(
            value: downloads,
            child: const SettingsScreen(initialCategory: 'storage-locations'),
          ),
        ),
      );
      await settle(t, 3);
      await t.pumpAndSettle();
      for (final episode in [false, true]) {
        final target = find.byKey(Key('storage-path-$episode'));
        await t.scrollUntilVisible(
          target,
          180,
          scrollable: find
              .descendant(
                of: find.byType(Scaffold).last,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(
          t.widget<SelectableText>(target).data,
          storage.destination(episode),
        );
      }
      if (BstvIdentity.name == 'GET ETV') {
        expect(find.textContaining('recording'), findsNothing);
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
  testWidgets('development look applies and Undo restores the exact profile', (
    t,
  ) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    await h.pumpApp(t, size: const Size(1440, 900));
    final original = h.model.prefs.bstvTheme.encode();
    Navigator.of(t.element(find.byType(Scaffold).first)).push(
      MaterialPageRoute<void>(
        builder: (_) => const SettingsScreen(initialCategory: 'appearance'),
      ),
    );
    await settle(t, 3);
    await t.pumpAndSettle();
    final button = find.byKey(const Key('development-appearance'));
    await t.ensureVisible(button);
    await t.pumpAndSettle();
    await t.tap(button);
    await t.pumpAndSettle();
    await t.tap(find.text('Apply appearance'));
    await settle(t, 3);
    await t.pumpAndSettle();
    expect(h.model.prefs.bstvTheme.interface.design.gradientBorders, isTrue);
    await t.tap(find.text('Undo').last);
    await settle(t, 3);
    await t.pumpAndSettle();
    expect(h.model.prefs.bstvTheme.encode(), original);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Demo appearance is isolated and the same design model persists',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      final original = h.model.prefs.bstvTheme.encode();
      final demo = DemoSession();
      await demo.initialize();
      await demo.model.applyBstvTheme(
        developmentAppearance(
          demo.model.prefs.bstvTheme,
          navy: BstvIdentity.name == 'GET ETV',
        ),
      );
      expect(
        demo.model.prefs.bstvTheme.interface.design.gradientBorders,
        isTrue,
      );
      expect(h.model.prefs.bstvTheme.encode(), original);
      demo.dispose();
    },
  );
}
