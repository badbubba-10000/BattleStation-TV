import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/app/prefs.dart';
import 'package:iptvmac/app/update_appearance_reset.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/core/release_update.dart';

void main() {
  late SharedPreferences storage;
  late AppPrefs prefs;
  late UpdateAppearanceReset reset;
  late String original;
  final from = UpdateVersion.parse('2.13.0+16');
  final target = UpdateVersion.parse('2.14.0+17');
  setUp(() async {
    SharedPreferences.setMockInitialValues({'playlist': '42'});
    storage = await SharedPreferences.getInstance();
    prefs = AppPrefs(storage);
    await prefs.saveCustomizationProfiles(
      prefs.customizationProfiles.add('Personal').updateActive(
        BstvThemePackage.defaults().withInterface(
          BstvThemePackage.defaults().interface.copyWith(radius: 30),
        ),
      ),
    );
    await prefs.saveLayoutOverride(DeviceLayoutProfile.tablet);
    original = prefs.customizationProfiles.encode();
    reset = UpdateAppearanceReset(prefs);
  });
  test('opt-in applies new defaults once and restores all saved profiles', () async {
    await reset.prepare(from, target);
    expect(prefs.customizationProfiles.encode(), original);
    expect(prefs.layoutOverride, DeviceLayoutProfile.tablet);
    expect(await reset.applyPending(target.key), isTrue);
    expect(prefs.bstvTheme.encode(), BstvThemePackage.defaults().encode());
    expect(prefs.customizationProfiles.profiles.length, 1);
    expect(prefs.layoutOverride, isNull);
    expect(storage.getString('playlist'), '42');
    expect(reset.hasBackup, isTrue);
    expect(await reset.applyPending(target.key), isFalse);
    await reset.restoreBackup();
    expect(prefs.customizationProfiles.encode(), original);
    expect(prefs.layoutOverride, DeviceLayoutProfile.tablet);
    expect(storage.getString('playlist'), '42');
  });
  test('old version startup cancels the request', () async {
    await reset.prepare(from, target);
    expect(await reset.applyPending(from.key), isFalse);
    expect(await reset.applyPending(target.key), isFalse);
    expect(prefs.customizationProfiles.encode(), original);
    expect(reset.hasBackup, isFalse);
  });
  test('unrelated newer version does not reset', () async {
    await reset.prepare(from, target);
    expect(await reset.applyPending('2.15.0+18'), isFalse);
    expect(prefs.customizationProfiles.encode(), original);
  });
  test('cancelled handoff and default keep do not reset', () async {
    await reset.prepare(from, target);
    await reset.cancel();
    expect(await reset.applyPending(target.key), isFalse);
    expect(prefs.customizationProfiles.encode(), original);
  });
  test('no newer version cannot queue a reset', () async {
    await expectLater(reset.prepare(from, from), throwsStateError);
    expect(storage.containsKey(UpdateAppearanceReset.pendingKey), isFalse);
  });
}
