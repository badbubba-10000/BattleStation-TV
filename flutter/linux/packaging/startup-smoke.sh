#!/usr/bin/env bash
# Run only inside the disposable CI container, as its synthetic non-root user.
set -euo pipefail
[[ $(id -u) != 0 ]] || { echo 'Smoke test must run as a normal user.' >&2; exit 1; }
binary=$1
"$binary" --bstv-smoke-test > "$HOME/startup.log" 2>&1 &
pid=$!
trap 'kill -TERM "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true' EXIT
found=false
for _ in $(seq 1 45); do
  if ! kill -0 "$pid" 2>/dev/null; then cat "$HOME/startup.log"; exit 1; fi
  if xdotool search --onlyvisible --pid "$pid" >/dev/null 2>&1; then found=true; break; fi
  sleep 1
done
[[ $found == true ]] || { cat "$HOME/startup.log"; echo 'No visible GTK/Flutter window.' >&2; exit 1; }
sleep 2
kill -0 "$pid"
if grep -E 'Unhandled exception|Segmentation fault|Failed to load dynamic library' "$HOME/startup.log"; then exit 1; fi
echo 'Non-root isolated startup produced a visible window; no playback or keyring acceptance is inferred.'
