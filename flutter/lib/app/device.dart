// Modified for BattleStation TV, 2026-11-22. See BSTV-NOTICE.md.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Whether the app runs on a TV (Android TV, Google TV, Fire TV): a remote control with a D-pad and no touch screen. Set once at start
/// by [detectTelevision]; widgets read it to lay out for the couch (big focus rings, rows to move along) and tests set it.
bool isTelevision = false;

/// The Windows app: a window with a mouse and a keyboard (no touch gestures, no system volume or brightness to swipe, no TV remote).
/// Set once by main on Windows; false everywhere else, also in tests (which set it to exercise the desktop player on any machine).
bool isDesktop = false;

/// Which releases the update check follows: the tags are "android-vX.Y.Z" and "windows-vX.Y.Z" in the same GitHub repository.
String get releaseChannel => updatePlatform == 'linux'
    ? 'linux'
    : isDesktop
    ? 'windows'
    : 'android';
bool desktopPlatform(TargetPlatform platform) =>
    platform == TargetPlatform.windows || platform == TargetPlatform.linux;

String nativeUpdatePlatform(
  TargetPlatform platform, {
  required bool desktop,
  String? flavor,
}) => platform == TargetPlatform.linux
    ? 'linux'
    : desktop
    ? 'windows'
    : flavor == 'tv'
    ? 'android-tv'
    : flavor == 'mobile'
    ? 'android-mobile'
    : 'android';

String get updatePlatform => nativeUpdatePlatform(
  defaultTargetPlatform,
  desktop: isDesktop,
  flavor: appFlavor,
);

/// A build for an app store (`--dart-define=STORE_BUILD=true`): the store updates the app, so the app does not look for APK updates on
/// GitHub (no banner, no setting): Google Play does not allow an app to update itself outside the store, and the GitHub APK is signed
/// with a different key anyway.
const bool storeBuild = bool.fromEnvironment('STORE_BUILD');

/// Asks Android (UiModeManager / the leanback feature). `--dart-define=FORCE_TV=true` forces TV mode on any device, for testing with an
/// emulator.
Future<bool> detectTelevision() async {
  if (isDesktop) return false;
  if (const bool.fromEnvironment('FORCE_TV')) return true;
  try {
    return await const MethodChannel('tv.battlestation.bstv/pip')
            .invokeMethod<bool>('isTelevision') ??
        appFlavor == 'tv';
  } catch (_) {
    return appFlavor ==
        'tv'; // fallback only when native detection is unavailable
  }
}

/// What has to stop before the app leaves on a TV (the player closes and saves its position). Hooks add and remove themselves.
final tvExitHooks = <void Function()>[];

/// Leaves the app: stops the hooks first, so no sound goes on in the background, then finishes the activity. Tests replace [tvExit].
Future<void> exitApp() async {
  for (final h in List.of(tvExitHooks)) {
    h();
  }
  await SystemNavigator.pop();
}

Future<void> Function() tvExit = exitApp;

/// A long press of Back on a TV remote closes the app, wherever it is (a short press only goes up one level). Fed with every key event;
/// returns true when the event is used up (the repeats of the long press, and its key-up).
class LongBackExit {
  LongBackExit({
    this.hold = const Duration(milliseconds: 700),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;
  final Duration hold;
  final DateTime Function() _clock;
  DateTime? _downAt;
  var _fired = false;

  static final _keys = {LogicalKeyboardKey.goBack, LogicalKeyboardKey.escape};

  bool handle(KeyEvent e) {
    if (!_keys.contains(e.logicalKey)) return false;
    if (e is KeyDownEvent) {
      _downAt = _clock();
      _fired = false;
      return false; // a short press goes on as a normal Back
    }
    if (e is KeyRepeatEvent) {
      if (_fired) return true;
      final at = _downAt;
      if (at == null || _clock().difference(at) < hold) return false;
      _fired = true;
      unawaited(tvExit());
      return true;
    }
    if (e is KeyUpEvent) {
      final was = _fired;
      _fired = false;
      _downAt = null;
      return was; // the key-up of a long press must not also go Back
    }
    return false;
  }
}

/// Presentation profiles never alter actual platform capabilities or update channels.
enum DeviceLayoutProfile { phone, tablet, desktop, television }

extension DeviceLayoutProfileLabel on DeviceLayoutProfile {
  String get label => switch (this) {
    DeviceLayoutProfile.phone => 'Phone',
    DeviceLayoutProfile.tablet => 'Tablet',
    DeviceLayoutProfile.desktop =>
      defaultTargetPlatform == TargetPlatform.linux
          ? 'Linux desktop'
          : 'Windows desktop',
    DeviceLayoutProfile.television => 'Television',
  };
}

DeviceLayoutProfile? detectedLayoutProfile;

DeviceLayoutProfile classifyLayoutProfile({
  required bool desktop,
  required bool television,
  required double shortestSideDp,
}) {
  if (desktop) return DeviceLayoutProfile.desktop;
  if (television) return DeviceLayoutProfile.television;
  return shortestSideDp >= 600
      ? DeviceLayoutProfile.tablet
      : DeviceLayoutProfile.phone;
}

/// Called once before opening preferences. Android's smallest width is stable
/// across rotation; the physical display is a fallback for older native builds.
Future<DeviceLayoutProfile> detectLayoutProfile() async {
  if (isDesktop) return DeviceLayoutProfile.desktop;
  if (isTelevision) return DeviceLayoutProfile.television;
  double width = 0;
  try {
    width =
        (await const MethodChannel('tv.battlestation.bstv/pip')
                .invokeMethod<int>('smallestScreenWidthDp'))
            ?.toDouble() ??
        0;
  } catch (_) {
    /* Older native build or test. */
  }
  if (width <= 0) {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isNotEmpty) {
      final display = views.first.display;
      width = display.size.shortestSide / display.devicePixelRatio;
    }
  }
  return classifyLayoutProfile(
    desktop: false,
    television: false,
    shortestSideDp: width,
  );
}
