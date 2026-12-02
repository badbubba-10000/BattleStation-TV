import 'dart:ffi';

import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/generated/libmpv/bindings.dart';
import 'package:media_kit/src/player/native/core/linux_checked_initialization.dart';

class _Mpv extends MPV {
  _Mpv({this.nullHandle = false, this.optionStatus = 0, this.initStatus = 0})
    : super(DynamicLibrary.process());
  final bool nullHandle;
  final int optionStatus, initStatus;
  final calls = <String>[];
  @override
  Pointer<mpv_handle> mpv_create() {
    calls.add('create');
    return nullHandle ? nullptr : Pointer.fromAddress(16);
  }

  @override
  int mpv_set_option_string(
    Pointer<mpv_handle> ctx,
    Pointer<Int8> name,
    Pointer<Int8> value,
  ) {
    expect(ctx.address, 16);
    calls.add('option');
    return optionStatus;
  }

  @override
  int mpv_initialize(Pointer<mpv_handle> ctx) {
    expect(ctx.address, 16);
    calls.add('initialize');
    return initStatus;
  }

  @override
  void mpv_destroy(Pointer<mpv_handle> ctx) {
    expect(ctx.address, 16);
    calls.add('destroy');
  }
}

void main() {
  test(
    'null creation never reaches a native option or initialization call',
    () {
      final api = _Mpv(nullHandle: true);
      expect(() => createLinuxMpv(api, {'vid': 'no'}), throwsStateError);
      expect(api.calls, ['create']);
    },
  );
  test('options are configured on a valid handle before initialization', () {
    final api = _Mpv();
    expect(createLinuxMpv(api, {'vid': 'no'}).address, 16);
    expect(api.calls, ['create', 'option', 'initialize']);
  });
  test('rejected pre-init option destroys the uninitialized handle once', () {
    final api = _Mpv(optionStatus: -5);
    expect(() => createLinuxMpv(api, {'vid': 'no'}), throwsStateError);
    expect(api.calls, ['create', 'option', 'destroy']);
  });
  test(
    'failed initialization destroys the handle and returns a Dart error',
    () {
      final api = _Mpv(initStatus: -3);
      expect(() => createLinuxMpv(api, {'vid': 'no'}), throwsStateError);
      expect(api.calls, ['create', 'option', 'initialize', 'destroy']);
    },
  );
}
