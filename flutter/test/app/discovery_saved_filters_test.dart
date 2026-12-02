import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iptvmac/app/prefs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'saved discovery filters are local and scoped to each playlist',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = AppPrefs(await SharedPreferences.getInstance());
      await prefs.saveDiscoveryFilter('1', {
        'id': 'one',
        'name': 'Action movies',
        'filter': {'genre': 'action'},
      });
      await prefs.saveDiscoveryFilter('2', {
        'id': 'two',
        'name': 'Comedy',
        'filter': {'genre': 'comedy'},
      });
      expect(prefs.savedDiscoveryFilters('1').single['name'], 'Action movies');
      expect(prefs.savedDiscoveryFilters('2').single['name'], 'Comedy');
      expect(prefs.savedDiscoveryFilters('all'), isEmpty);
      await prefs.deleteDiscoveryFilter('1', 'one');
      expect(prefs.savedDiscoveryFilters('1'), isEmpty);
      expect(prefs.savedDiscoveryFilters('2'), hasLength(1));
    },
  );

  test('saved discovery filters are capped at twenty and malformed data is ignored', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = AppPrefs(await SharedPreferences.getInstance());
    for (var i = 0; i < 22; i++) {
      await prefs.saveDiscoveryFilter('all', {
        'id': '$i',
        'name': 'Filter $i',
        'filter': {'text': '$i'},
      });
    }
    final filters = prefs.savedDiscoveryFilters('all');
    expect(filters, hasLength(20));
    expect(filters.first['id'], '2');
    expect(filters.last['id'], '21');
  });
}
