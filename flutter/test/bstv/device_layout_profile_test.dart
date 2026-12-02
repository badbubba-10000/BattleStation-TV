import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/app/prefs.dart';
import 'package:iptvmac/bstv/dashboard_model.dart';
import 'package:iptvmac/bstv/theme_package.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    detectedLayoutProfile = null;
    isDesktop = false;
    isTelevision = false;
  });
  test('desktop and TV take precedence over display size', () {
    expect(
      classifyLayoutProfile(
        desktop: true,
        television: false,
        shortestSideDp: 320,
      ),
      DeviceLayoutProfile.desktop,
    );
    expect(
      classifyLayoutProfile(
        desktop: false,
        television: true,
        shortestSideDp: 1080,
      ),
      DeviceLayoutProfile.television,
    );
    expect(
      classifyLayoutProfile(
        desktop: false,
        television: false,
        shortestSideDp: 599,
      ),
      DeviceLayoutProfile.phone,
    );
    expect(
      classifyLayoutProfile(
        desktop: false,
        television: false,
        shortestSideDp: 600,
      ),
      DeviceLayoutProfile.tablet,
    );
  });
  test('override survives restart; layout changes preserve the selected appearance', () async {
    detectedLayoutProfile = DeviceLayoutProfile.desktop;
    SharedPreferences.setMockInitialValues({'appearance': 'light'});
    final storage = await SharedPreferences.getInstance();
    final prefs = AppPrefs(storage);
    expect(prefs.bstvTheme.appearance, 'light');
    await prefs.saveBstvTheme(prefs.bstvTheme);
    final original = prefs.bstvTheme.encode();
    await prefs.saveLayoutOverride(DeviceLayoutProfile.phone);
    expect(prefs.effectiveLayout(1000), DeviceLayoutProfile.phone);
    expect(prefs.bstvTheme.encode(), original);
    expect(prefs.dashboardLayoutDevice(1200, 900), DashboardDevice.phone);
    final theme = BstvThemePackage.defaults();
    await prefs.saveBstvTheme(
      theme.withInterface(theme.interface.copyWith(radius: 23)),
    );
    final restored = AppPrefs(storage);
    expect(restored.layoutOverride, DeviceLayoutProfile.phone);
    expect(restored.bstvTheme.interface.radius, 23);
    await restored.saveLayoutOverride(null);
    expect(restored.bstvTheme.interface.radius, 23);
    expect(restored.effectiveLayout(320), DeviceLayoutProfile.desktop);
    await restored.saveLayoutOverride(DeviceLayoutProfile.phone);
    expect(restored.bstvTheme.interface.radius, 23);
  });
  test('unknown preference falls back to automatic; rotation does not change detected class', () async {
    detectedLayoutProfile = DeviceLayoutProfile.tablet;
    SharedPreferences.setMockInitialValues({
      'bstv.deviceLayoutOverride.v1': 'unknown',
    });
    final prefs = AppPrefs(await SharedPreferences.getInstance());
    expect(prefs.layoutOverride, isNull);
    expect(prefs.effectiveLayout(320), DeviceLayoutProfile.tablet);
    expect(prefs.effectiveLayout(1000), DeviceLayoutProfile.tablet);
  });
}
