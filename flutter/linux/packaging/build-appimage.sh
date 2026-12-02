#!/usr/bin/env bash
# Linux x86-64 only. Uses existing toolchains; never downloads packaging tools.
set -euo pipefail
[[ $(uname -s) == Linux && $(uname -m) == x86_64 ]] || { echo 'A native Linux x86-64 build host is required.' >&2; exit 1; }
project=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
binary=battlestation-tv
app_id=tv.battlestation.bstv
prefix=BattleStation-TV
flutter=${FLUTTER:-flutter}
: "${LINUXDEPLOY:?Set LINUXDEPLOY to an existing verified linuxdeploy executable}"
: "${APPIMAGETOOL:?Set APPIMAGETOOL to an existing verified appimagetool executable}"
: "${DEPENDENCY_NOTICES_DIR:?Provide reviewed native dependency notices and corresponding-source information}"
[[ -x "$LINUXDEPLOY" && -x "$APPIMAGETOOL" && -d "$DEPENDENCY_NOTICES_DIR" ]] || { echo 'Packaging prerequisites unavailable.' >&2; exit 1; }
[[ -n $(find "$DEPENDENCY_NOTICES_DIR" -type f -print -quit) ]] || { echo 'Reviewed native dependency notices are empty.' >&2; exit 1; }
for tool in clang cmake ninja pkg-config ldd sha256sum; do command -v "$tool" >/dev/null; done
pkg-config --exists gtk+-3.0 mpv libsecret-1 sqlite3
version=$(sed -n 's/^version: *//p' "$project/pubspec.yaml" | tr -d '\r')
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+\+[0-9]+$ ]] || { echo 'Unsupported project version.' >&2; exit 1; }
cd -- "$project"
"$flutter" pub get
"$flutter" build linux --release --target-platform linux-x64
bundle="$project/build/linux/x64/release/bundle"
[[ -x "$bundle/$binary" && -d "$bundle/data/flutter_assets" && -f "$bundle/lib/libflutter_linux_gtk.so" ]] || { echo 'Incomplete Flutter Linux bundle.' >&2; exit 1; }
stage=$(mktemp -d "$project/build/appimage-stage.XXXXXX")
# Only remove the freshly created staging directory, never installation/data paths.
trap '[[ -n ${stage:-} && $stage == "$project/build/appimage-stage."* ]] && rm -rf -- "$stage"' EXIT
appdir="$stage/AppDir"
mkdir -p "$appdir/usr/lib/$app_id" "$appdir/usr/bin" "$appdir/usr/share/applications" "$appdir/usr/share/pixmaps" "$appdir/usr/share/doc/$app_id"
cp -a "$bundle/." "$appdir/usr/lib/$app_id/"
ln -s "../lib/$app_id/$binary" "$appdir/usr/bin/$binary"
cp "$project/linux/packaging/$app_id.desktop" "$appdir/usr/share/applications/"
cp "$project/linux/packaging/$app_id.png" "$appdir/usr/share/pixmaps/"
cp "$project/linux/packaging/AppRun" "$appdir/AppRun"
chmod +x "$appdir/AppRun"
cp "$project/LICENSE" "$appdir/usr/share/doc/$app_id/LICENSE"
for notice in "$project"/*NOTICE*.md; do [[ ! -f $notice ]] || cp "$notice" "$appdir/usr/share/doc/$app_id/"; done
cp -a "$DEPENDENCY_NOTICES_DIR" "$appdir/usr/share/doc/$app_id/native-dependencies"
libraries=()
for spec in 'mpv:libmpv.so' 'libsecret-1:libsecret-1.so' 'sqlite3:libsqlite3.so'; do
  package=${spec%%:*}; name=${spec#*:}
  file="$(pkg-config --variable=libdir "$package")/$name"
  [[ -f $file ]] || { echo "Missing native library: $name" >&2; exit 1; }
  libraries+=(--library "$file")
done
"$LINUXDEPLOY" --appdir "$appdir" --executable "$appdir/usr/lib/$app_id/$binary" --desktop-file "$appdir/usr/share/applications/$app_id.desktop" --icon-file "$appdir/usr/share/pixmaps/$app_id.png" "${libraries[@]}"
# Check the actual assembled libraries. This does not establish clean-machine or
# codec/driver compatibility; those require execution on representative hosts.
while IFS= read -r -d '' file; do
  deps=$(LD_LIBRARY_PATH="$appdir/usr/lib:$appdir/usr/lib/$app_id/lib" ldd "$file" 2>&1) || { echo "Dependency audit failed: $file" >&2; exit 1; }
  [[ $deps != *'not found'* ]] || { echo "Missing packaged dependency: $file" >&2; exit 1; }
done < <(find "$appdir" -type f \( -name '*.so' -o -name '*.so.*' \) -print0)
out="$project/build/linux-appimage"
mkdir -p "$out"
output="$out/$prefix-${version%+*}-Build-${version##*+}-Linux-x86_64.AppImage"
[[ ! -e $output ]] || { echo 'Output already exists; preserve it before creating another candidate.' >&2; exit 1; }
ARCH=x86_64 VERSION="$version" "$APPIMAGETOOL" "$appdir" "$output"
[[ -s $output ]] || { echo 'AppImage output missing.' >&2; exit 1; }
(cd -- "$out" && sha256sum "$(basename -- "$output")" > "$(basename -- "$output").sha256")
printf 'Created development candidate (runtime acceptance pending): %s\n' "$output"
