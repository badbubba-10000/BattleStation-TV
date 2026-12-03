# Exact media_kit 1.2.6 local Linux guard

Original: https://pub.dev/packages/media_kit/versions/1.2.6 ; MIT license retained. No dependency version upgrade.

Linux-only changes: check mpv_create before option calls, check option/init status, clean up failed handles, propagate initialization errors to the public readiness future, and dispose failed initialization safely. Both native-callable and restricted-execmem isolate paths use the same guard. Windows/Android initializer branches preserve the original sequence.

The application Linux runner resets only LC_NUMERIC after GTK startup and before the Flutter engine starts. libmpv 0.37 rejects non-C numeric locales; upstream 1.2.6 failed to check the null result. Application options and hardware-decoding defaults are preserved.

R5: checked diagnostic log-threshold control supports temporary FFmpeg response-status inspection during Linux network opening. The engine drops back to warn on progress or failure; raw protocol traces are never retained or displayed.
