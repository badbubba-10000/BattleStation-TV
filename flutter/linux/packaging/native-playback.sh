#!/usr/bin/env bash
set -euo pipefail
[[ $(id -u) != 0 ]] || { echo 'Native playback must run as a normal user.' >&2; exit 1; }
binary=$1
fixtures=$HOME/native-fixtures
mkdir -p "$fixtures" "$HOME/runtime"
chmod 700 "$HOME/runtime"
export XDG_RUNTIME_DIR=$HOME/runtime
ffmpeg -hide_banner -loglevel error -y -f lavfi -i 'testsrc2=size=320x180:rate=24' \
  -f lavfi -i 'sine=frequency=440:sample_rate=48000' -t 10 -c:v libx264 \
  -preset ultrafast -pix_fmt yuv420p -c:a aac -movflags +faststart "$fixtures/fixture.mp4"
ffmpeg -hide_banner -loglevel error -y -i "$fixtures/fixture.mp4" -c copy -f mpegts "$fixtures/fixture.ts"
if ! pulseaudio --start --exit-idle-time=-1 --log-target="file:$HOME/pulse.log"; then
  echo 'Isolated PulseAudio startup failed.' >&2
  cat "$HOME/pulse.log" >&2
  exit 1
fi
pactl load-module module-null-sink sink_name=nativeqa >/dev/null
pactl set-default-sink nativeqa
parec --device=nativeqa.monitor --format=s16le --rate=48000 --channels=2 --raw > "$fixtures/audio-output.pcm" &
recorder=$!
trap 'kill "$recorder" 2>/dev/null || true; pulseaudio --kill 2>/dev/null || true' EXIT
# The host starts with a non-C locale just like a normal GTK desktop session.
# The runner must normalize only LC_NUMERIC before Flutter/media_kit starts.
timeout 180s env LC_ALL=en_US.UTF-8 LIBGL_ALWAYS_SOFTWARE=1 GDK_BACKEND=x11 \
  "$binary" --bstv-playback-test "--fixture-dir=$fixtures" > "$HOME/native-playback.log" 2>&1 || {
    cat "$HOME/native-playback.log"; exit 1;
  }
kill "$recorder" 2>/dev/null || true
wait "$recorder" 2>/dev/null || true
cat "$HOME/native-playback.log"
grep -q '^NATIVE_PLAYBACK_ALL_PASS' "$HOME/native-playback.log"
[[ $(grep -c '^NATIVE_PLAYBACK_PASS ' "$HOME/native-playback.log") == 7 ]]
if grep -E 'Unhandled exception|Segmentation fault|Failed to load dynamic library' "$HOME/native-playback.log"; then exit 1; fi
python3 - "$fixtures/audio-output.pcm" <<'PY'
import array, pathlib, sys
samples = array.array('h', pathlib.Path(sys.argv[1]).read_bytes())
assert samples and max(abs(x) for x in samples) > 100, 'No non-silent native audio output captured'
print('PASS: actual application emitted non-silent decoded audio to the isolated PulseAudio sink.')
PY
echo 'PASS: installed application movie/episode/live paths, native frames/audio, switching, repeated lifecycle, early disposal and graceful failure.'
