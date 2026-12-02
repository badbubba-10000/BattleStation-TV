// Local Linux-only correction to media_kit 1.2.6, MIT licensed; see LICENSE.
import 'dart:ffi';
import 'package:media_kit/ffi/ffi.dart';
import 'package:media_kit/generated/libmpv/bindings.dart' as generated;

/// Never pass a failed mpv_create result to an option setter. mpv_create can
/// return null for a non-C numeric locale, not just allocation failure.
Pointer<generated.mpv_handle> createLinuxMpv(
  generated.MPV mpv,
  Map<String, String> options,
) {
  final handle = mpv.mpv_create();
  if (handle == nullptr) {
    throw StateError(
        'libmpv could not create a player. Check LC_NUMERIC=C and available memory.');
  }
  try {
    for (final entry in options.entries) {
      final name = entry.key.toNativeUtf8();
      final value = entry.value.toNativeUtf8();
      try {
        final status =
            mpv.mpv_set_option_string(handle, name.cast(), value.cast());
        if (status < 0) {
          throw StateError(
              'libmpv rejected initialization option ${entry.key} ($status).');
        }
      } finally {
        calloc.free(name);
        calloc.free(value);
      }
    }
    final status = mpv.mpv_initialize(handle);
    if (status < 0) {
      throw StateError('libmpv initialization failed ($status).');
    }
    return handle;
  } catch (_) {
    mpv.mpv_destroy(handle);
    rethrow;
  }
}
