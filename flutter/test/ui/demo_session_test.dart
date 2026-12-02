import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/ui/demo_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('demo session does not replace real preferences or provider accounts', () async {
    SharedPreferences.setMockInitialValues({'appearance': 'light', 'sentinel': 'keep'});
    final real = await SharedPreferences.getInstance();
    final demo = DemoSession(appVersion: '2.9.0+12');
    await demo.initialize();
    try {
      expect(demo.model.accounts.single.name, 'Fictional demo library');
      expect(demo.titles.where((i) => i.type == ItemType.movie), isNotEmpty);
      expect(demo.titles.where((i) => i.type == ItemType.live).isNotEmpty, true);
      expect(demo.titles.every((i) => i.directURL == null && i.icon == null), isTrue);
      expect(demo.episodes, isNotEmpty);
      await demo.preferences.setString('appearance', 'dark');
      expect(real.getString('appearance'), 'light');
      expect(real.getString('sentinel'), 'keep');
      await demo.unlocks.unlock('logo');
      expect(real.containsKey(demo.unlocks.storageKey), isFalse);
      demo.signIn(true);
      demo.backup();
      expect(demo.backups.length, 1);
      final updater = demo.model.updater;
      expect(updater.installed?.key, '2.9.0+12');
      expect(updater.simulationOnly, isTrue);
      expect(updater.lastAttempt, isNull);
      expect(updater.lastSuccess, isNull);
      expect(updater.supported, isFalse);
      await updater.check(startup: true);
      await updater.check(scheduledCheck: true);
      expect(updater.lastAttempt, isNull);
      await updater.check(manual: true);
      expect(demo.updateResult, contains('No GitHub request'));
      expect(updater.lastAttempt, isNotNull);
      expect(updater.lastSuccess, isNull);
      expect(updater.release, isNull);
      expect(updater.newer, isFalse);
      await demo.checkUpdates();
      expect(demo.updateResult, contains('Simulation complete'));
      expect(real.getKeys().where((key) => key.startsWith('updates.v2.')), isEmpty);
      await demo.model.sync();
      expect(demo.model.syncMessage, isNull);
    } finally {
      demo.dispose();
    }
  });
}
