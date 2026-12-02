import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/ui/catalog_display.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('twelve catalog modes and independent device and section settings', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(CatalogMode.values.length, 12);
    for (final mode in CatalogMode.values) {
      final config = CatalogDisplayConfig(mode: mode, width: 210, gap: 16, columns: 5);
      expect(await config.save(prefs, DeviceLayoutProfile.desktop, ItemType.movie), isTrue);
      final saved = CatalogDisplayConfig.read(prefs, DeviceLayoutProfile.desktop, ItemType.movie);
      expect(saved.mode, mode);
      expect(saved.width, 210);
      expect(saved.gap, 16);
      expect(saved.columns, 5);
      expect(CatalogDisplayConfig.read(prefs, DeviceLayoutProfile.desktop, ItemType.series).mode, CatalogMode.auto);
      expect(CatalogDisplayConfig.read(prefs, DeviceLayoutProfile.television, ItemType.movie).mode, CatalogMode.auto);
    }
  });
  test('custom columns remain bounded on narrow screens and bad values recover', () async {
    const config = CatalogDisplayConfig(mode: CatalogMode.custom, columns: 16);
    expect(config.columnCount(220, 160, 12), 2);
    expect(config.columnCount(50, 160, 12), 1);
    SharedPreferences.setMockInitialValues({CatalogDisplayConfig.key(DeviceLayoutProfile.phone, ItemType.movie): 'unknown|-3|999|1000'});
    final prefs = await SharedPreferences.getInstance();
    final saved = CatalogDisplayConfig.read(prefs, DeviceLayoutProfile.phone, ItemType.movie);
    expect(saved.mode, CatalogMode.auto);
    expect(saved.width, 96);
    expect(saved.gap, 28);
    expect(saved.columns, 16);
  });
}
