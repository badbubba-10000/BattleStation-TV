import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/app/app.dart';
import 'package:iptvmac/bstv/identity.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/bstv/feature_models.dart';
import 'package:iptvmac/bstv/feature_store.dart';
import 'package:iptvmac/bstv/dvr_service.dart';
import 'package:iptvmac/bstv/interface_presets.dart';
import 'package:iptvmac/bstv/preview_navigation.dart';
import 'package:iptvmac/bstv/dvr_screen.dart';
import 'package:iptvmac/core/models.dart';

import '../app/harness.dart';

void main() {
  test('in-app notices record state transitions once and respect notification preference', () async {
    final h = await Harness.createPlain(withAccount: true, sync: true),
        store = FeatureStore(':memory:');
    final dvr = DvrService(store, h.model, 'recordings');
    addTearDown(() {
      dvr.dispose();
      store.close();
      h.model.dispose();
      h.db.close();
    });
    final events = <RecordingNotice>[];
    final sub = dvr.notices.listen(events.add);
    addTearDown(sub.cancel);
    final channel = Item.all(h.model.db.raw)
        .firstWhere((v) => v.type == ItemType.live);
    final start = DateTime.now().add(const Duration(hours: 1));
    final job = RecordingJob(
      id: 'test-a',
      accountId: channel.accountId,
      channelKey: channelKey(channel),
      channelName: channel.name,
      title: 'Test schedule',
      directory: 'recordings',
      start: start,
      end: start.add(const Duration(minutes: 10)),
    );
    dvr.schedule(job);
    await Future<void>.delayed(Duration.zero);
    expect(events.single.state, 'scheduled');
    dvr.schedule(job);
    await Future<void>.delayed(Duration.zero);
    expect(events.length, 1);
    dvr.cancel(job);
    await Future<void>.delayed(Duration.zero);
    expect(events.last.state, 'cancelled');
    expect(dvr.recordingActivity.length, 2);
    dvr.recordingNotifications = false;
    dvr.schedule(
      RecordingJob(
        id: 'test-b',
        accountId: channel.accountId,
        channelKey: channelKey(channel),
        channelName: channel.name,
        title: 'Muted schedule',
        directory: 'recordings',
        start: start,
        end: start.add(const Duration(minutes: 10)),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(events.length, 2);
  });
  if (BstvIdentity.name == 'GET ETV') {
    test(
      'GET legacy themes retain their arrangement and allow DVR without Guide',
      () {
        final old = BstvThemePackage.defaults().toJson();
        old['dashboardOrder'] = [
          'featured',
          'movies',
          'series',
          'favorites',
          'downloads',
        ];
        old['hiddenWidgets'] = <String>[];
        final imported = BstvThemePackage.decode(
          const JsonEncoder().convert(old),
        );
        expect(imported.dashboardOrder.last, 'dvr');
        expect(imported.hiddenWidgets, contains('dvr'));
        expect(imported.dashboardOrder, isNot(contains('guide')));
        expect(BstvThemePackage.defaultOrder, contains('dvr'));
        BstvPreviewNavigation.requestedDestination.value = null;
        BstvPreviewNavigation.navigate(6);
        expect(BstvPreviewNavigation.requestedDestination.value, 6);
        BstvPreviewNavigation.navigate(1);
        expect(BstvPreviewNavigation.requestedDestination.value, 6);
        BstvPreviewNavigation.navigate(2);
        expect(BstvPreviewNavigation.requestedDestination.value, 6);
        BstvPreviewNavigation.requestedDestination.value = null;
      },
    );
    test('Navy Submarine Command changes real presentation, shape and background without becoming factory default', () {
      final factory = BstvThemePackage.defaults();
      final next = BstvInterfacePreset.all
          .firstWhere((p) => p.name == 'Navy Submarine Command')
          .buildTheme();
      expect(next.interface.presentation, 'streaming');
      expect(next.interface.design.controlRadius, 4);
      expect(next.colors.values['primary'], 0xFFC5A453);
      expect(next.colors.values['background'], 0xFF050D19);
      expect(next.backgrounds.scopes['global']!.builtin, 'get-sonar');
      expect(factory.backgrounds.scopes, isEmpty);
      expect(factory.colors.values['background'], 0xFF07101F);
      expect(next.dashboardOrder, isNot(contains('guide')));
    });
    testWidgets(
      'GET DVR navigation is real while standalone Live and Guide remain absent',
      (t) async {
        final h = await Harness.create(t, withAccount: true, sync: true);
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(1600, 1000);
        addTearDown(t.view.reset);
        await t.pumpWidget(IptvApp(model: h.model));
        await settle(t, 3);
        await t.pumpAndSettle();
        expect(find.text('Live TV'), findsNothing);
        expect(find.text('TV Guide'), findsNothing);
        expect(find.text('DVR'), findsOneWidget);
        await t.tap(find.text('DVR'));
        await t.pumpAndSettle();
        expect(find.byType(DvrScreen), findsOneWidget);
        expect(find.text('Record / Schedule'), findsOneWidget);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}
