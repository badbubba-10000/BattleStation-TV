import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/bstv/accent_picker.dart';
import 'package:iptvmac/bstv/theme_package.dart';

void main() {
  test('HEX accepts six digits with optional hash', () {
    expect(parseAccentHex('#00BFFF'), 0xff00bfff);
    expect(parseAccentHex(' 7c3aed '), 0xff7c3aed);
    expect(accentHex(0xff00000a), '#00000A');
    for (final invalid in ['', '#123', 'FF123456', 'GG0000', '##123456']) {
      expect(parseAccentHex(invalid), isNull);
    }
  });
  test('custom opaque accent round trips through existing theme schema', () {
    final json = BstvThemePackage.defaults().toJson()..['accent'] = 0xff123456;
    expect(BstvThemePackage.decode(jsonEncode(json)).accentArgb, 0xff123456);
    for (final invalid in [-1, 0x00123456, 0x100000000]) {
      json['accent'] = invalid;
      expect(() => BstvThemePackage.decode(jsonEncode(json)), throwsFormatException);
    }
  });
}
