import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iptvmac/app/app.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/app/prefs.dart';
import 'package:iptvmac/bstv/dashboard_model.dart';
import 'package:iptvmac/bstv/home_rows.dart';
import 'package:iptvmac/bstv/interface_colors.dart';
import 'package:iptvmac/bstv/interface_presets.dart';
import 'package:iptvmac/bstv/premium_appearance.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/ui/adaptive_navigation.dart';
import 'package:iptvmac/ui/page_notice.dart';
import 'package:iptvmac/ui/streaming_hub.dart';
import 'package:iptvmac/ui/theme.dart';
import '../app/harness.dart';

void main() {
  tearDown(() { isDesktop = false; isTelevision = false; detectedLayoutProfile = null; });
  test('factory Streaming Hub defaults keep editing off and retain saved profiles', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await SharedPreferences.getInstance();
    final prefs = AppPrefs(storage);
    final factory = BstvThemePackage.defaults();
    expect(factory.encode(), BstvInterfacePreset.factoryPreset.buildTheme().encode());
    expect(factory.interface.presentation, 'streaming');
    expect(factory.interface.homeRows, isFalse);
    expect(factory.interface.editableHome, isFalse);
    expect(prefs.layoutOverride, isNull);
    expect(prefs.useStreamingLayout(400), isTrue);
    expect(prefs.useStreamingLayout(900), isTrue);
    final editable = factory.withInterface(factory.interface.copyWith(homeRows: true));
    for (final device in DashboardDevice.values) {
      final layout = editable.layoutFor(device);
      expect(layout.widgets.length, 11);
      expect(layout.toJson(), factoryHomeRows(device).toJson());
      expect(layout.widgets.every((w) => w.width == layout.canvasWidth), isTrue);
    }
    final original = editable.layoutFor(DashboardDevice.desktop);
    final custom = editable.withLayout(DashboardLayout(device: original.device,
      widgets: [original.widgets.last.copyWith(visible: false)]));
    await prefs.saveBstvTheme(custom);
    await prefs.saveLayoutOverride(DeviceLayoutProfile.tablet);
    expect(AppPrefs(storage).bstvTheme.encode(), custom.encode());
    final reset = resetFactoryAppearance(custom);
    expect(reset.layoutFor(DashboardDevice.desktop).toJson(), custom.layoutFor(DashboardDevice.desktop).toJson());
    await prefs.saveBstvTheme(factory);
    expect(prefs.layoutOverride, DeviceLayoutProfile.tablet);
    expect(prefs.bstvTheme.interface.presentation, 'streaming');
    expect(prefs.bstvTheme.interface.homeRows, isFalse);
    expect(prefs.bstvTheme.layouts, isEmpty);
    expect(reset.interface.homeRows, isTrue);
  });
  testWidgets('fresh desktop displays Streaming Hub and can enable editable cinematic Home', (t) async {
    final h = await Harness.create(t, withAccount: true, sync: true);
    isDesktop = true;
    detectedLayoutProfile = DeviceLayoutProfile.desktop;
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1280, 900);
    addTearDown(t.view.reset);
    await t.pumpWidget(IptvApp(model: h.model));
    await settle(t, 3);
    await t.pumpAndSettle();
    expect(find.byType(StreamingHubShell), findsOneWidget);
    expect(find.byKey(const Key('hub-edition-brand')), findsOneWidget);
    final brand = find.descendant(of: find.byKey(const Key('hub-edition-brand')), matching: find.byType(Text));
    expect(t.widget<Text>(brand).data, 'BattleStation TV');
    expect(t.widget<Text>(brand).style?.fontSize, 18);
    final logo = find.byKey(const Key('bstv-navigation-logo'));
    final title = find.byKey(const Key('bstv-navigation-title'));
    expect(logo, findsOneWidget);
    expect(title, findsOneWidget);
    expect((t.widget<Image>(logo).image as AssetImage).assetName, 'assets/icon/icon.png');
    expect(t.getCenter(logo).dx, lessThan(t.getCenter(title).dx));
    expect(t.getSize(logo).width, 32);
    expect(find.byType(StreamingHome), findsOneWidget);
    expect(find.byType(ConfigurableHomeRows), findsNothing);
    expect(h.model.prefs.bstvTheme.interface.homeRows, isFalse);
    final current = h.model.prefs.bstvTheme;
    await h.model.applyBstvTheme(current.withInterface(current.interface.copyWith(homeRows: true)));
    await settle(t, 3);
    await t.pumpAndSettle();
    expect(find.byType(ConfigurableHomeRows), findsOneWidget);
    expect(find.text('Edit Home rows'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('compact navigation retains full semantics and never forces smaller text', (t) async {
    final semantics = t.ensureSemantics();
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Align(alignment: Alignment.topLeft,
      child: MediaQuery(data: const MediaQueryData(textScaler: TextScaler.linear(2.5)),
        child: SizedBox(width: 64, child: AdaptiveNavigationContent(label: 'Downloads', icon: Icons.download))),
    ))));
    expect(find.bySemanticsLabel('Downloads'), findsOneWidget);
    expect(find.text('Downloads'), findsNothing);
    expect(find.byIcon(Icons.download), findsOneWidget);
    expect(t.takeException(), isNull);
    semantics.dispose();
  });
  test('banner text styles interpolate across factory and customized themes', () {
    for (final brightness in Brightness.values) {
      final base = Brand.theme(brightness);
      final custom = const InterfaceColors(values: {'notification': 0xff123456}).apply(base);
      final high = Brand.theme(brightness, high: true);
      for (final from in [base, custom, high]) {
        for (final to in [base, custom, high]) {
          expect(from.bannerTheme.contentTextStyle?.inherit, to.bannerTheme.contentTextStyle?.inherit);
          expect(() => ThemeData.lerp(from, to, .5), returnsNormally);
        }
      }
    }
  });
  testWidgets('page notices reserve space, expire, retain warning actions and use theme colors', (t) async {
    final messenger = GlobalKey<ScaffoldMessengerState>();
    var bottom = 0, reviewed = 0;
    final theme = const InterfaceColors(values: {'notification': 0xff123456}).apply(Brand.theme(Brightness.dark));
    await t.pumpWidget(MaterialApp(theme: theme, scaffoldMessengerKey: messenger,
      home: Scaffold(body: Column(children: [const Spacer(), TextButton(onPressed: () => bottom++, child: const Text('Bottom control'))]))));
    messenger.currentState!.showPageNotice(const SnackBar(content: Text('Saved')));
    await t.pumpAndSettle();
    final banner = find.byType(MaterialBanner);
    expect(banner, findsOneWidget);
    expect(t.getRect(banner).overlaps(t.getRect(find.text('Bottom control'))), isFalse);
    expect(Theme.of(t.element(banner)).bannerTheme.backgroundColor, const Color(0xff123456));
    await t.tap(find.text('Bottom control'));
    expect(bottom, 1);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(banner, findsNothing);
    messenger.currentState!.showPageNotice(SnackBar(content: const Text('Warning'), persist: true,
      action: SnackBarAction(label: 'Review', onPressed: () => reviewed++)));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 30));
    expect(find.text('Warning'), findsOneWidget);
    await t.tap(find.text('Review'));
    await t.pumpAndSettle();
    expect(reviewed, 1);
    expect(banner, findsNothing);
    expect(t.takeException(), isNull);
  });
}
