import 'package:iptvmac/bstv/home_rows_controls.dart';
import 'package:iptvmac/bstv/interface_layout.dart';
import 'package:iptvmac/bstv/interface_presets.dart';
import 'package:iptvmac/core/user_data.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/core/library_organizer.dart';
import 'package:iptvmac/bstv/dashboard_sources.dart';
import 'package:iptvmac/ui/mobile_hub_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iptvmac/app/app.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/app/prefs.dart';
import 'package:iptvmac/bstv/customization_profiles.dart';
import 'package:iptvmac/bstv/dashboard_editor_model.dart';
import 'package:iptvmac/bstv/dashboard_model.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/ui/streaming_hub.dart';

import '../app/harness.dart';

BstvThemePackage editableHome() => BstvInterfacePreset.all
    .firstWhere((p) => p.name == 'Streaming Hub')
    .buildTheme()
    .withInterface(
      const InterfaceLayout(
        presentation: 'streaming',
        homeRows: true,
        heroPresentation: 'carousel',
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    isDesktop = false;
    isTelevision = false;
    detectedLayoutProfile = null;
  });
  test(
    'native first-install classification covers all five target device kinds',
    () async {
      const channel = MethodChannel('tv.battlestation.bstv/pip');
      for (final d in [
        (true, false, 390, DeviceLayoutProfile.desktop),
        (false, false, 390, DeviceLayoutProfile.phone),
        (false, false, 800, DeviceLayoutProfile.tablet),
        (false, true, 390, DeviceLayoutProfile.television),
        (false, true, 1080, DeviceLayoutProfile.television),
      ]) {
        isDesktop = d.$1;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              channel,
              (call) async => call.method == 'isTelevision' ? d.$2 : d.$3,
            );
        isTelevision = await detectTelevision();
        detectedLayoutProfile = await detectLayoutProfile();
        SharedPreferences.setMockInitialValues({});
        final prefs = AppPrefs(await SharedPreferences.getInstance());
        expect(prefs.effectiveLayout(390), d.$4);
        expect(prefs.layoutOverride, isNull);
      }
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    },
  );
  test('legacy appearances recover while changing layout preserves the active theme', () async {
    detectedLayoutProfile = DeviceLayoutProfile.desktop;
    final root = BstvThemePackage.defaults(),
        phone = BstvThemePackage.defaults().withInterface(
          BstvThemePackage.defaults().interface.copyWith(radius: 23),
        );
    final rootRaw = CustomizationProfiles.initial(root).encode(),
        phoneRaw = CustomizationProfiles.initial(phone).encode();
    SharedPreferences.setMockInitialValues({
      'bstv.profiles.v1': rootRaw,
      'bstv.profiles.v1.phone': phoneRaw,
      'bstv.previousInterface.v1.phone.default': root.encode(),
      'bstv.previousInterface.v1.default': phone.encode(),
      'bstv.deviceLayoutOverride.v1': 'phone',
      'playlist': '42',
    });
    final storage = await SharedPreferences.getInstance(),
        prefs = AppPrefs(await SharedPreferences.getInstance());
    await prefs.migrateAppearanceProfiles();
    expect(prefs.bstvTheme.encode(), phone.encode());
    expect(prefs.customizationProfiles.profiles.length, 2);
    for (final layout in DeviceLayoutProfile.values) {
      await prefs.saveLayoutOverride(layout);
      expect(prefs.bstvTheme.encode(), phone.encode());
    }
    await prefs.saveLayoutOverride(null);
    expect(AppPrefs(storage).bstvTheme.encode(), phone.encode());
    expect(storage.getString('bstv.profiles.v1'), rootRaw);
    expect(storage.getString('bstv.profiles.v1.phone'), phoneRaw);
    expect(prefs.playlist, '42');
    expect(prefs.previousInterface?.encode(), root.encode());
    expect(
      prefs.customizationProfiles.profiles.any(
        (p) => p.theme.encode() == root.encode(),
      ),
      isTrue,
    );
  });
  test(
    'existing manual choice is retained when newer preference keys are absent',
    () async {
      SharedPreferences.setMockInitialValues({
        'bstv.deviceLayoutOverride.v1': 'tablet',
        'appearance': 'light',
      });
      final storage = await SharedPreferences.getInstance(),
          prefs = AppPrefs(await SharedPreferences.getInstance());
      await prefs.migrateAppearanceProfiles();
      isTelevision = true;
      detectedLayoutProfile = DeviceLayoutProfile.television;
      expect(
        AppPrefs(storage).effectiveLayout(1000),
        DeviceLayoutProfile.tablet,
      );
      expect(prefs.bstvTheme.appearance, 'light');
    },
  );
  test(
    'factory rows support reorder add remove sizing visibility undo and export',
    () {
      var theme = editableHome();
      final layout = theme.layoutFor(DashboardDevice.desktop),
          editor = DashboardEditorModel(
            theme.layoutFor(DashboardDevice.desktop),
          );
      final original = layout.widgets.first.id;
      editor.reorder(original, 1);
      expect(editor.draft.widgets[1].id, original);
      editor.undo();
      expect(editor.draft.widgets.first.id, original);
      editor.redo();
      expect(editor.draft.widgets[1].id, original);
      final row = editor.draft.widgets.first;
      editor.update(
        row.copyWith(
          width: 800,
          height: 480,
          visible: false,
          displayStyle: 'landscape',
          sourceScope: 'all',
          maxItems: 7,
        ),
      );
      editor.add(DashboardKind.movies);
      editor.remove(editor.draft.widgets.last.id);
      theme = theme.withLayout(editor.draft);
      final restored = BstvThemePackage.decode(theme.encode());
      expect(restored.interface.homeRows, isTrue);
      expect(
        restored.layoutFor(DashboardDevice.desktop).toJson(),
        editor.draft.toJson(),
      );
      expect(
        restored.layoutFor(DashboardDevice.phone).widgets.first.width,
        400,
      );
      editor.dispose();
    },
  );
  testWidgets(
    'manual phone geometry is independent of the appearance on a wide desktop',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.model.applyBstvTheme(editableHome());
      isDesktop = true;
      detectedLayoutProfile = DeviceLayoutProfile.desktop;
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1280, 1000);
      addTearDown(t.view.reset);
      final theme = h.model.prefs.bstvTheme.encode();
      await h.model.applyDeviceLayout(DeviceLayoutProfile.phone);
      await t.pumpWidget(IptvApp(model: h.model, locale: const Locale('en')));
      await settle(t, 3);
      expect(find.byType(MobileHubScaffold), findsOneWidget);
      expect(h.model.prefs.bstvTheme.encode(), theme);
      await h.model.applyDeviceLayout(DeviceLayoutProfile.desktop);
      await t.pumpAndSettle();
      expect(find.byType(MobileHubScaffold), findsNothing);
      expect(h.model.prefs.bstvTheme.encode(), theme);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'all-playlist row sources include other playlists and invalidate the shared cache',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      late Item saved;
      h.model.editLibrary((d) {
        final account = Account(
          name: 'Other synthetic playlist',
          kind: AccountKind.m3u,
        ).insert(d);
        saved = Item(
          accountId: account.id!,
          type: ItemType.movie,
          name: 'Other watchlist title',
          streamId: 'saved-other',
        );
        saved.insert(d);
        UserData.saveProgress(
          d,
          accountId: account.id!,
          type: ItemType.movie,
          streamId: saved.streamId,
          position: 60,
          duration: 600,
        );
        LibraryOrganizer.toggleWatchlist(d, saved);
      });
      final row = DashboardInstance(
        id: 'all-watchlist',
        kind: DashboardKind.movies,
        sort: 'watchlist',
        sourceScope: 'all',
      );
      expect(
        dashboardSourceItems(h.model, row, null)!.map((i) => i.name),
        contains(saved.name),
      );
      expect(
        dashboardSourceItems(
          h.model,
          row,
          h.model.account!.id,
        )!.map((i) => i.name),
        isNot(contains(saved.name)),
      );
      for (final source in ['history', 'continue']) {
        expect(
          dashboardSourceItems(
            h.model,
            row.copyWith(sort: source),
            null,
          )!.map((i) => i.name),
          contains(saved.name),
        );
      }
      final cached = h.model.allOrganizedLibrary;
      expect(identical(cached, h.model.allOrganizedLibrary), isTrue);
      h.model.toggleWatchlist(saved);
      expect(identical(cached, h.model.allOrganizedLibrary), isFalse);
      expect(
        dashboardSourceItems(h.model, row, null)!.map((i) => i.name),
        isNot(contains(saved.name)),
      );
    },
  );
  testWidgets(
    'Settings quick controls act on individual factory row instances',
    (t) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.model.applyBstvTheme(editableHome());
      detectedLayoutProfile = DeviceLayoutProfile.desktop;
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1440, 1100);
      addTearDown(t.view.reset);
      await t.pumpWidget(IptvApp(model: h.model, locale: const Locale('en')));
      await settle(t, 3);
      await t.tap(find.widgetWithText(ActionChip, 'Edit Home rows'));
      await settle(t, 3);
      await t.pumpAndSettle();
      expect(find.byType(HomeRowsQuickControls), findsOneWidget);
      final toggle = find.byKey(const ValueKey('home-toggle-home-watchlist'));
      await t.ensureVisible(toggle);
      await t.pumpAndSettle();
      await t.tap(toggle);
      await settle(t, 3);
      await t.pumpAndSettle();
      var rows = h.model.prefs.bstvTheme
          .layoutFor(DashboardDevice.desktop)
          .widgets;
      expect(rows.firstWhere((r) => r.id == 'home-watchlist').visible, isFalse);
      expect(rows.firstWhere((r) => r.id == 'home-continue').visible, isTrue);
      final earlier = find.byKey(const ValueKey('home-earlier-home-watchlist'));
      await t.ensureVisible(earlier);
      await t.pumpAndSettle();
      await t.tap(earlier);
      await settle(t, 3);
      await t.pumpAndSettle();
      rows = h.model.prefs.bstvTheme.layoutFor(DashboardDevice.desktop).widgets;
      expect(rows.indexWhere((r) => r.id == 'home-watchlist'), 4);
      await t.pumpWidget(const SizedBox());
    },
  );
  for (final style in ['carousel', 'landscape', 'grid', 'list', 'compact']) {
    testWidgets('factory $style customization persists and fits 250% text', (
      t,
    ) async {
      final h = await Harness.create(t, withAccount: true, sync: true);
      await h.model.applyBstvTheme(editableHome());
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 1000);
      t.platformDispatcher.textScaleFactorTestValue = 2.5;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final theme = h.model.prefs.bstvTheme,
          row = h.model.prefs.bstvTheme
              .layoutFor(DashboardDevice.phone)
              .widgets
              .firstWhere((r) => r.sort == 'recentMovies')
              .copyWith(
                title: 'My movie row',
                x: 0,
                y: 0,
                width: 400,
                height: 480,
                maxItems: 2,
                displayStyle: style,
                backgroundArgb: 0xff123456,
              );
      await h.model.applyBstvTheme(
        theme.withLayout(
          DashboardLayout(device: DashboardDevice.phone, widgets: [row]),
        ),
      );
      await t.pumpWidget(IptvApp(model: h.model, locale: const Locale('en')));
      await settle(t, 3);
      await t.pumpAndSettle();
      expect(find.byType(ConfigurableHomeRows), findsOneWidget);
      final title = find.text('My movie row');
      await t.scrollUntilVisible(
        title,
        200,
        scrollable: find
            .descendant(
              of: find.byType(ConfigurableHomeRows),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.pumpAndSettle();
      expect(title, findsOneWidget);
      expect(t.takeException(), isNull);
      expect(
        AppPrefs(h.model.prefs.updateStorage).bstvTheme
            .layoutFor(DashboardDevice.phone)
            .widgets
            .single
            .toJson(),
        row.toJson(),
      );
      await t.pumpWidget(const SizedBox());
    });
  }
}
