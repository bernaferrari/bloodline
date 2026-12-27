#!/bin/sh
# Exercise the packaged process, the Launch Services environment and Metal.
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
# The default run must also work unattended in CI. Opt in from a checkout
# in Documents to exercise macOS privacy prompts with a disposable fixture.
base=$tmp
if [ "${BLOOD_PROBE_DOCUMENTS:-0}" = 1 ]; then
    case "$PWD/" in
        "$HOME/Documents/"*) base="$PWD/out" ;;
        *) echo 'Run this probe from a checkout under Documents.' >&2; exit 1 ;;
    esac
fi
fixture=$(mktemp -d "$base/Launch Check.XXXXXXXX")
trap 'chmod 700 "$fixture"; rm -rf "$tmp" "$fixture"' EXIT
app="$tmp/Bloodline.app"
ditto "$PWD/out/Bloodline.app" "$app"
codesign --verify --deep --strict "$app"
git_fixture() {
    env -i HOME="$tmp" PATH=/usr/bin:/bin GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
        /usr/bin/git -C "$fixture" -c core.hooksPath=/dev/null -c user.name=Fixture -c user.email=fixture@example.invalid "$@"
}
# open -W can race a short-lived render and fail in kevent after the
# application exits. Wait for the final PNG chunk from this invocation.
launch_frame() {
    /usr/bin/open -n -g -j "$app" --stderr "$1" --args --read-only --render "$2" "$3"
    python3 - "$2" <<'PYWAIT'
from pathlib import Path
import sys, time
frame = Path(sys.argv[1])
end = time.monotonic() + 60
while time.monotonic() < end:
    if frame.exists() and frame.read_bytes().endswith(b"\0\0\0\0IEND\xaeB\x60\x82"):
        break
    time.sleep(.05)
else:
    raise SystemExit("Launch Services did not produce a complete frame within 60 seconds")
PYWAIT
}
git_fixture init -q -b main
git_fixture commit -q --allow-empty -m 'First launch'
launch_frame "$tmp/cold.err" "$tmp/cold.png" "$fixture"
if [ -s "$tmp/cold.err" ]; then
    if grep -Fq 'Git rev-parse --show-toplevel timed out' "$tmp/cold.err"; then
        echo 'Git rev-parse --show-toplevel timed out. Check folder access, then repeat the probe.' >&2
    else
        echo "Cold startup reported a diagnostic. Check folder access." >&2
    fi
    exit 1
fi
echo "Launch Services cold checkout passed"
swift scripts/window-launch.swift "$app" "$fixture"
# POSIX denial exercises the inaccessible-folder route without changing
# the user's macOS privacy database. The next launch must still succeed.
if [ "$(id -u)" != 0 ]; then
    blocked="$fixture"
    chmod 000 "$blocked"
    launch_frame "$tmp/denied.err" "$tmp/denied.png" "$blocked"
    chmod 700 "$blocked"
    test -s "$tmp/denied.png"
    grep -Eiq 'Cannot resolve|Could not start|Could not read|Git rev-parse' "$tmp/denied.err"
    if grep -Fq "$blocked" "$tmp/denied.err"; then
        echo "Unexpected repository path in startup diagnostic" >&2
        exit 1
    fi
    if cmp -s "$tmp/cold.png" "$tmp/denied.png"; then
        echo "Denied directory unexpectedly rendered the checkout" >&2
        exit 1
    fi
    echo "Launch Services denied directory handled"
fi
for n in 1 2 3; do
    launch_frame "$tmp/err$n" "$tmp/frame$n.png" "$fixture"
    if [ ! -s "$tmp/frame$n.png" ] || grep -Eiq 'timed out|cannot resolve|could not read|failed' "$tmp/err$n"; then
        echo "Warm startup failed on iteration $n." >&2
        exit 1
    fi
    cmp "$tmp/cold.png" "$tmp/frame$n.png"
    echo "Launch Services read $n matched cold startup"
done
