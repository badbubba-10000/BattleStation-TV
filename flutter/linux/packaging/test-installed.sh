#!/usr/bin/env bash
# This script is destructive ONLY to its fresh, disposable CI container.
# Never use it on the user's server or an existing desktop installation.
set -euo pipefail
[[ ${BSTV_DISPOSABLE_CI_CONTAINER:-} == yes && -f /.dockerenv ]] || { echo 'Disposable CI container required.' >&2; exit 1; }
[[ $(id -u) == 0 ]] || { echo 'Container package tests require root; the application test does not.' >&2; exit 1; }
apt-get -o Acquire::Retries=2 -o Acquire::http::Timeout=30 update
DEBIAN_FRONTEND=noninteractive apt-get install --no-install-recommends -y python3 dbus-x11 xvfb xauth xdotool procps libgl1-mesa-dri ffmpeg locales pulseaudio pulseaudio-utils openssl ca-certificates curl
localedef -i en_US -f UTF-8 en_US.UTF-8
mapfile -t packages < <(find /artifacts -maxdepth 1 -name '*.deb' -type f)
[[ ${#packages[@]} == 1 ]] || { echo 'Expected exactly one edition package.' >&2; exit 1; }
deb=${packages[0]}
package=$(dpkg-deb --field "$deb" Package)
version=$(dpkg-deb --field "$deb" Version)
arch=$(dpkg-deb --field "$deb" Architecture)
expected=$(python3 -c 'import json; print(json.load(open("/ci/debian.json"))["package"])')
app_id=$(python3 -c 'import json; print(json.load(open("/ci/debian.json"))["application_id"])')
[[ $package == "$expected" && $arch == amd64 && $version == 2.14.0-17 ]]
if dpkg-query -W "$package" >/dev/null 2>&1; then echo 'Container is not clean.' >&2; exit 1; fi
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
# A synthetic prior package revision tests dpkg upgrade behavior without
# claiming that a previous Linux application release was tested.
dpkg-deb --raw-extract "$deb" "$work/previous"
sed -i 's/^Version: .*/Version: 2.14.0-16/' "$work/previous/DEBIAN/control"
dpkg-deb --root-owner-group --build "$work/previous" "$work/previous.deb"
DEBIAN_FRONTEND=noninteractive apt-get install -y "$work/previous.deb"
useradd --create-home --shell /bin/bash qa
# install -d applies ownership only to the leaf; explicitly own XDG parents.
install -d -o qa -g qa /home/qa/.config /home/qa/.cache /home/qa/.local /home/qa/.local/share
for path in "/home/qa/.config/$app_id" "/home/qa/.local/share/$app_id" "/home/qa/.cache/$app_id"; do
  install -d -o qa -g qa "$path"
  printf 'synthetic-user-data\n' > "$path/preserve-test"
  chown qa:qa "$path/preserve-test"
done
DEBIAN_FRONTEND=noninteractive apt-get install -y "$deb"
python3 /ci/probe-locale.py
python3 /ci/probe-http.py
[[ $(dpkg-query -W -f='${Version}' "$package") == "$version" ]]
[[ $(dpkg-query -W -f='${Architecture}' "$package") == amd64 ]]
test -x "/usr/bin/$package"
test -f "/usr/share/applications/$app_id.desktop"
test -f "/usr/share/pixmaps/$app_id.png"
# No SDKs or compilers were installed in this container.
for tool in flutter dart clang cmake ninja; do
  if command -v "$tool" >/dev/null; then echo "Unexpected developer tool: $tool" >&2; exit 1; fi
done
python3 -c 'import ctypes; ctypes.CDLL("libmpv.so.2")'
runuser -u qa -- env HOME=/home/qa LIBGL_ALWAYS_SOFTWARE=1 GDK_BACKEND=x11 \
  dbus-run-session -- xvfb-run -a bash /ci/startup-smoke.sh "/usr/bin/$package"
# Direct plugin inspection must resolve the bundle's Flutter engine without
# LD_LIBRARY_PATH; the installed app additionally exercises the actual plugin.
ldd "/opt/$package/lib/libmedia_kit_video_plugin.so" > "$work/plugin-ldd.log"
cat "$work/plugin-ldd.log"
if grep -q 'not found' "$work/plugin-ldd.log"; then exit 1; fi
# Synthetic CA is trusted only inside this disposable CI container.
install -d -o qa -g qa /home/qa/native-fixtures
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj '/CN=BSTV Synthetic QA Root' -keyout "$work/ca.key" -out "$work/ca.crt" 2>/dev/null
openssl req -newkey rsa:2048 -nodes -subj '/CN=localhost' -keyout "$work/server.key" -out "$work/server.csr" 2>/dev/null
printf 'subjectAltName=DNS:localhost,IP:127.0.0.1\nextendedKeyUsage=serverAuth\n' > "$work/server.ext"
openssl x509 -req -in "$work/server.csr" -CA "$work/ca.crt" -CAkey "$work/ca.key" -CAcreateserial -days 1 -extfile "$work/server.ext" -out "$work/server.crt" 2>/dev/null
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj '/CN=localhost' -addext 'subjectAltName=DNS:localhost,IP:127.0.0.1' -keyout "$work/bad.key" -out "$work/bad.crt" 2>/dev/null
install -m 644 "$work/ca.crt" /usr/local/share/ca-certificates/bstv-synthetic-qa.crt
update-ca-certificates >/dev/null
for file in server.crt server.key bad.crt bad.key; do install -o qa -g qa -m 600 "$work/$file" "/home/qa/native-fixtures/$file"; done
runuser -u qa -- env HOME=/home/qa \
  dbus-run-session -- xvfb-run -a -s '-screen 0 1280x720x24' \
  bash /ci/native-playback.sh "/usr/bin/$package"
DEBIAN_FRONTEND=noninteractive apt-get install --reinstall -y "$deb"
apt-get remove -y "$package"
test ! -e "/opt/$package"
test ! -e "/usr/bin/$package"
test ! -e "/usr/share/applications/$app_id.desktop"
for path in "/home/qa/.config/$app_id" "/home/qa/.local/share/$app_id" "/home/qa/.cache/$app_id"; do
  grep -qx 'synthetic-user-data' "$path/preserve-test"
done
echo 'PASS: package metadata, dependency installation, synthetic upgrade/reinstall, non-root window startup and data-preserving removal.'
