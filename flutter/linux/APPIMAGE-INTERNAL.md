# Internal legacy AppImage tooling

Not a Build 17 R2 distribution output. The native DEB is the only current Linux package target.

# Native Linux foundation — Build 17 R1

This is unpublished **2.14.0+17** source infrastructure. No Linux binary or
AppImage has been compiled or executed on the current Windows development host.
Ubuntu, Linux Mint, Debian and Fedora compatibility remains unverified.

## Linux build environment

Use a native **x86-64 Linux** development host with the same Flutter/Dart release
as the Windows checkpoint (Dart SDK constraint: `^3.13.5`). Do not use Wine. No
WSL distribution, VM or host OS change is performed by this checkpoint.

Reference Debian/Ubuntu build prerequisites (run on the Linux build host only):

```bash
sudo apt-get install clang cmake ninja-build pkg-config libgtk-3-dev \
  libstdc++-12-dev liblzma-dev libmpv-dev libepoxy-dev libsecret-1-dev \
  libsqlite3-dev libasound2-dev desktop-file-utils
flutter doctor -v
flutter pub get
flutter test --concurrency=2 test/app/linux_foundation_test.dart
flutter analyze
flutter build linux --release --target-platform linux-x64
```

The actual resolved Linux plugins require GTK, libmpv/epoxy, libsecret and ALSA.
SQLite native assets and other resolved native libraries must be checked in the
completed bundle. Do not replace signing identities or upgrade dependencies as a
workaround for missing host prerequisites. Build on the oldest Linux distribution
you intend to support, then execute tests on each target; packaging cannot remove
glibc, GPU-driver or desktop-service compatibility constraints.

The runtime needs a graphical desktop, working audio/graphics drivers and an
unlocked Secret Service provider (for example GNOME Keyring or a compatible
desktop keyring) on the session bus. Secrets remain in secure storage; there is
no plaintext-password fallback. Headless CI alone cannot establish playback,
hardware decoding, keyring or window-manager compatibility.

## Integration

- GTK runner supplies native window resizing, edition-specific application ID,
  title/icon lookup, desktop keyboard/mouse controls and fullscreen handling.
- Linux storage capacity uses `statvfs` space available to the current user.
  A failed capacity lookup is an explicit recording error, not invented free
  space. FAT filesystem maximum file size is reported when identified.
- Support/preferences/cache paths use the existing `path_provider` XDG-backed
  implementation and the runner's distinct GTK application ID. The existing
  edition storage subdirectory and credential-key prefixes are preserved.
  Artwork's temporary cache key is additionally edition-specific on Linux.
- Downloads use the existing engine and the XDG Downloads directory, in an
  edition-specific subfolder; recording defaults stay in app support storage.
  Folder selection is enabled for Linux without Android SAF commands.
- No changes are made to existing Windows/Android data locations, saved themes,
  factory appearance choices or provider accounts.
- Existing in-app notifications remain available. Linux desktop notification
  service integration, suspend/resume and termination behavior require Linux
  testing; recording/download continuation after process exit is not promised.

## AppImage candidate packaging

Provide locally installed, independently verified `linuxdeploy` and
`appimagetool` executables. This script does not download packaging tools.
Provide a reviewed directory containing the native dependencies' license notices
and the applicable corresponding-source/source-offer information. Flutter's
compiled notices and project licenses also remain in the bundle.

```bash
export LINUXDEPLOY=/absolute/path/to/linuxdeploy-x86_64.AppImage
export APPIMAGETOOL=/absolute/path/to/appimagetool-x86_64.AppImage
export DEPENDENCY_NOTICES_DIR=/absolute/path/to/reviewed-native-notices
bash linux/packaging/build-appimage.sh
```

The script builds one Linux bundle, stages its files/assets and the existing
approved icon, explicitly deploys dynamically loaded mpv/secret/SQLite libraries,
audits shared-library resolution, and creates one versioned x86-64 AppImage plus
its SHA-256 file under `build/linux-appimage/`. Missing prerequisites, failed
tools, existing output or unresolved libraries stop packaging. It never installs
system software, copies user credentials, publishes assets or overwrites a
published package. A packaging success is a development candidate, not evidence
of offline/clean-machine or distribution acceptance.

AppImage execution may require the host's FUSE compatibility support. If FUSE
cannot be used, type-2 AppImages support an extract-and-run fallback:

```bash
chmod +x ./Application.AppImage
./Application.AppImage --appimage-extract-and-run
# Alternatively extract to a new empty folder and execute squashfs-root/AppRun.
```

Do not replace an installed AppImage while it is running. Keep the previous file
for rollback. Application data lives outside the AppImage and must not be deleted
when changing executable versions.

## Updates and acceptance gates

Linux release selection requires this edition's exact
`PREFIX-VERSION-Build-N-Linux-x86_64.AppImage` asset and its `.sha256` companion.
It retains the existing trusted GitHub repository, numeric version comparison,
download cancellation and digest checks. A non-executing ELF/type-2/x86-64 header
check rejects incompatible containers. A header or checksum alone is not an
independent publisher signature.

Linux **automatic installation/replacement is deliberately unavailable at R1**.
About & Updates offers verified downloads and manual handoff instructions. No
Windows registry, PowerShell or installer commands execute on Linux, and an
install request does not interrupt playback. The optional appearance-only update
reset remains available on its existing supported Windows/Android install paths.

Before Linux acceptance: compile on a suitable host; verify native dependency and
license closure; test coexistence, secure credentials and restart persistence;
exercise actual Live TV/movie/series playback, hardware decoding when available,
fullscreen, downloads, DVR/storage limits, backups, file pickers, notifications,
Wayland/X11 and representative target distributions. No Apple support is added.

Primary references:
[Flutter Linux setup](https://docs.flutter.dev/platform-integration/linux/setup),
[Flutter Linux distribution](https://docs.flutter.dev/platform-integration/linux/building),
[AppImage linuxdeploy guide](https://github.com/AppImage/docs.appimage.org/blob/master/source/packaging-guide/from-source/linuxdeploy-user-guide.rst).
