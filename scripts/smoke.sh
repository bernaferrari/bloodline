#!/bin/sh
# All writes happen inside a fresh repository. The app runs only read jobs.
set -eu
cd "$(dirname "$0")/.."
bin=${1:-out/lizard}
mkdir -p out
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp" XDG_CONFIG_HOME="$tmp/.config"
repo="$tmp/orchard"
mkdir "$repo"
fixture_git() {
    env -i PATH="$PATH" HOME="$tmp" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
        GIT_AUTHOR_DATE="$stamp" GIT_COMMITTER_DATE="$stamp" \
        git -C "$repo" -c core.hooksPath=/dev/null -c user.name="$author" -c user.email="${author%% *}@example.invalid" "$@"
}
author="Ana Lima"
stamp="2026-12-01T10:30:00Z"
fixture_git init -q -b main
cp -f assets/bloodline.png "$repo/lizard.png"
fixture_git add -- lizard.png
commit_file() {
    printf '%s\n' "$2" > "$repo/$1"
    fixture_git add -- "$1"
    fixture_git commit -q -m "$3"
}
commit_file README.md '# Orchard' 'Start the orchard field guide'
stamp="2026-12-03T11:00:00Z"
commit_file guide.md 'Prune after harvest.' 'Document the pruning schedule'
fixture_git switch -q -c feature/forecast
stamp="2026-12-06T10:30:00Z"
author="Theo Martin"
commit_file forecast.ts 'export const forecastDays = 5' 'Add a five-day weather forecast'
stamp="2026-12-08T10:30:00Z"
commit_file forecast.ts 'export const forecastDays = 7' 'Show the full week at a glance'
fixture_git switch -q main
author="Ana Lima"
stamp="2026-12-10T10:30:00Z"
commit_file crops.ts 'export const crops = ["pear", "apple"]' 'Index the first two crops'
stamp="2026-12-11T10:30:00Z"
fixture_git merge -q --no-ff feature/forecast -m 'Merge the weekly forecast'
fixture_git tag v1.0
fixture_git switch -q -c design/calendar
author="Jo Kim"
stamp="2026-12-13T10:30:00Z"
commit_file calendar.ts 'export const startOfWeek = 1' 'Start the week on Monday'
fixture_git switch -q main
stamp="2026-12-16T10:30:00Z"
author="Theo Martin"
commit_file irrigation.ts 'export const wateringMinutes = 30' 'Set a baseline watering duration'
fixture_git switch -q -c feature/rainfall
stamp="2026-12-17T10:30:00Z"
commit_file rainfall.ts 'export const rainfall = [0, 3, 14, 8, 0, 0, 4]' 'Track rainfall for each day'
fixture_git switch -q main
stamp="2026-12-18T10:30:00Z"
author="Ana Lima"
commit_file crops.ts 'export const crops = ["pear", "apple", "cherry"]' 'Add cherry trees to the guide'
stamp="2026-12-20T10:30:00Z"
fixture_git merge -q --no-ff feature/rainfall -m 'Merge rainfall measurements'
stamp="2026-12-21T10:30:00Z"
commit_file irrigation.ts 'import { rainfall } from "./rainfall"

export function wateringMinutes(day: number) {
  const rain = rainfall[day] ?? 0
  return Math.max(0, 30 - rain * 3)
}' 'Adjust watering time after rainfall'
fixture_git switch -q -c feature/soil-moisture
stamp="2026-12-22T10:30:00Z"
author="Jo Kim"
commit_file moisture.ts 'export const target = 0.6' 'Set a soil moisture target'
fixture_git switch -q main
stamp="2026-12-24T10:30:00Z"
author="Ana Lima"
printf '%s\n' 'import { wateringMinutes } from "./irrigation"

test("skips watering on rainy days", () => {
  expect(wateringMinutes(2)).toBe(0)
})' > "$repo/irrigation.test.ts"
fixture_git add -- irrigation.test.ts
commit_file irrigation.ts 'import { rainfall } from "./rainfall"

const maxMinutes = 30
const rainWeight = 3

export function wateringMinutes(day: number) {
  const rain = rainfall[day] ?? 0
  if (rain >= 10) return 0

  return Math.max(0, maxMinutes - rain * rainWeight)
}' 'Skip irrigation after heavy rain'
"$bin" --view merge --render "$PWD/out/merge.png" "$repo"
test -s out/merge.png

# The presentation cap must leave the full index and working bytes alone.
python3 - "$repo/guide.md" <<'PYLARGE'
from pathlib import Path
import sys
Path(sys.argv[1]).write_text('Sea level, air temperature, rain and soil moisture. ' + '\n' + ('Track the amount of rain since the last irrigation cycle.\n' * 42000))
PYLARGE
large=$(fixture_git hash-object -- guide.md)
"$bin" --read-only --changes --render "$tmp/large.png" "$repo"
test -s "$tmp/large.png"
test "$large" = "$(fixture_git hash-object -- guide.md)"
fixture_git restore -- guide.md
if command -v sips >/dev/null; then
    sips -Z 160 assets/bloodline.png --out "$repo/lizard.png" >/dev/null
    "$bin" --view comparison --render "$PWD/out/comparison.png" "$repo"
    fixture_git restore -- lizard.png
fi
printf '%s\n' 'Use the rain gauge before starting irrigation.' >> "$repo/guide.md"
fixture_git add -- guide.md
printf '%s\n' 'export const forecastDays = 10' > "$repo/forecast.ts"
printf '%s\n' 'Mulch before summer.' > "$repo/notes.md"
fixture_git remote add origin "$tmp/remote"
fixture_git update-ref refs/remotes/origin/main "$(fixture_git rev-parse feature/soil-moisture)"
fixture_git status --porcelain=v1 -z > "$tmp/before"
"$bin" --render "$PWD/out/history.png" "$repo"
"$bin" --changes --render "$PWD/out/changes.png" "$repo"
for view in inbox account narrow contrast bloodline bloodline-trace bloodline-highlight bloodline-no-faces bloodline-orbit bloodline-replay bloodline-flat crimson crimson-day crimson-welcome crimson-settings crimson-changes avatars dots branch-reveal branch-only detail patch-files image settings configuration repository-settings cherry-merge selection branches sync compact split commands tree commit welcome; do
    "$bin" --view "$view" --render "$PWD/out/$view.png" "$repo"
    test -s "$PWD/out/$view.png"
done
mkdir -p "$XDG_CONFIG_HOME/git-lizard/avatars"
cp -f assets/bloodline.png "$XDG_CONFIG_HOME/git-lizard/avatars/jo@example.invalid.png"
"$bin" --view portrait --render "$PWD/out/portrait.png" "$repo"
"$bin" --view bloodline --render "$PWD/out/orbit-portraits.png" "$repo"
for other in bloodline-no-faces bloodline-highlight orbit-portraits; do
    if cmp -s out/bloodline.png "out/$other.png"; then
        echo "Orbit author rendering did not change for $other" >&2
        exit 1
    fi
done
fixture_git status --porcelain=v1 -z > "$tmp/after"
cmp "$tmp/before" "$tmp/after"

# Rehearse both kinds of selection without applying anything.
(
    repo="$tmp/selection-lab"
    mkdir "$repo"
    fixture_git init -q -b main
    commit_file irrigation.ts 'const spring = 6
const summer = 12
const autumn = 8
const winter = 0

export function duration(day: number) {
  const water = day > 2
  return water ? summer : winter
}

export function threshold() {
  return 0.8
}' 'Calculate seasonal watering'
    fixture_git branch feature/forecast
    commit_file forecast.ts 'const tomorrow = true' 'Schedule a forecast'
    commit_file soil.ts 'const soil = "loam"' 'Add soil type'
    commit_file forecast.ts 'const tomorrow = false' 'fixup! Schedule a forecast'
    commit_file soil.ts 'const soil = "clay"' 'squash! Add soil type'
    "$bin" --view autosquash --render "$PWD/out/autosquash.png" "$repo"
    sed 's/const spring = 6/const spring = 9/;s/return 0.8/return 0.6/' "$repo/irrigation.ts" > "$tmp/edit"
    cp -f "$tmp/edit" "$repo/irrigation.ts"
    for view in selected-lines selected-split;do
        "$bin" --view "$view" --render "$PWD/out/$view.png" "$repo"
        cmp "$tmp/edit" "$repo/irrigation.ts"
        fixture_git diff --cached --quiet
    done
)
# Never touch the developer checkout. Compare all refs, status and the
# primary object store across both isolated integration trials.
(
    repo="$tmp/greenhouse"
    mkdir "$repo"
    fixture_git init -q -b main
    commit_file schedule summer 'Start watering calendar'
    fixture_git switch -qc feature/moisture
    commit_file sensor 'water when dry' 'Use readings from soil sensors'
    fixture_git switch -q main
    for title in 'Add weekly rainfall measurements' 'Handle empty readings' 'Show weather alerts' 'Refresh forecast after midnight' 'Use metric units'; do
        commit_file schedule "$title" "$title"
    done
    snapshot() {
        fixture_git show-ref
        fixture_git status --porcelain=v1 -z
        fixture_git count-objects -v
    }
    snapshot > "$tmp/clean"
    for view in branch-dialog review-note cherry cherry-result cherry-stage integrate integrate-small integrate-replay studio rebase integration-review; do
        "$bin" --view "$view" --render "$PWD/out/$view.png" "$repo"
    done
    snapshot > "$tmp/previewed"
    cmp "$tmp/clean" "$tmp/previewed"
    fixture_git switch -q feature/moisture
    # No fetch. Only the locally recorded remote tips feed the composer.
    fixture_git remote add origin https://github.com/example/greenhouse.git
    fixture_git update-ref refs/remotes/origin/main "$(fixture_git rev-parse main)"
    fixture_git update-ref refs/remotes/origin/feature/moisture "$(fixture_git rev-parse HEAD)"
    snapshot > "$tmp/published"
    "$bin" --view review-draft --render "$PWD/out/review-draft.png" "$repo"
    test -s "$PWD/out/review-draft.png"
    "$bin" --view publish --render "$PWD/out/publish.png" "$repo"
    test -s "$PWD/out/publish.png"
    snapshot > "$tmp/drafted"
    cmp "$tmp/published" "$tmp/drafted"
    fixture_git remote remove origin
    commit_file schedule 'Follow the sensor' 'Replace weekly schedule with sensor data'
    fixture_git switch -q main
    "$bin" --view integrate --render "$PWD/out/branches-conflict.png" "$repo"
    for op in rebase merge; do
        if fixture_git "$op" feature/moisture >"$tmp/log" 2>&1; then exit 1; fi
        test -n "$(fixture_git ls-files -u)"
        snapshot > "$tmp/conflicted"
        "$bin" --render "$PWD/out/$op-conflict.png" "$repo"
        "$bin" --view resolve --render "$PWD/out/$op-resolve.png" "$repo"
        snapshot > "$tmp/reopened"
        cmp "$tmp/conflicted" "$tmp/reopened"
        fixture_git "$op" --abort
    done
)

test -s out/history.png && test -s out/changes.png
if [ "$(uname -s)" = Darwin ]; then
    swift scripts/button-spacing.swift
    swift scripts/graph-render.swift
fi
gg="$(dirname "$bin")/gg"
if test -x "$gg"; then
    "$gg" request git.stage "$repo" --input '{"files":["forecast.ts"]}' --json > "$tmp/queued.json"
    for view in request approval; do
        "$bin" --view "$view" --render "$PWD/out/$view.png" "$repo"
        test -s "out/$view.png"
    done
    fixture_git status --porcelain=v1 -z > "$tmp/reviewed"
    cmp "$tmp/before" "$tmp/reviewed"

    # APFS cannot create an invalid UTF-8 name on disk. Inject it directly
    # into this disposable index beside a valid lookalike.
    printf '100644 %s\todd-\377\0' "$(fixture_git rev-parse HEAD:guide.md)" | fixture_git update-index -z --index-info
    printf '100644 %s\todd-�\0' "$(fixture_git rev-parse HEAD:guide.md)" | fixture_git update-index -z --index-info
    "$gg" status "$repo" --json | python3 -c 'import json,sys; paths = {f["path"] for f in json.load(sys.stdin)["staged"]}; assert {"//bytes:6f64642dff", "odd-�"} <= paths'
    fixture_git restore --staged -- 'odd-*'
    fixture_git status --porcelain=v1 -z > "$tmp/byte-roundtrip"
    cmp "$tmp/before" "$tmp/byte-roundtrip"
fi

# Hostile inherited index/config, local Git hooks, a symlinked ledger and
# local filter. Real desktop reads must leave both Git and the target alone.
mkdir "$tmp/hooks"
printf '#!/bin/sh\ntouch "%s"\n' "$tmp/triggered" > "$tmp/hooks/post-index-change"
chmod +x "$tmp/hooks/post-index-change"
fixture_git config core.hooksPath "$tmp/hooks"
printf 'unchanged' > "$tmp/target"
ln -s "$tmp/target" "$repo/.git/lizard-blood-v1.json"
GIT_INDEX_FILE="$tmp/foreign" GIT_DIR="$tmp/missing" GIT_CONFIG_COUNT=1 \
    GIT_CONFIG_KEY_0=core.fsmonitor GIT_CONFIG_VALUE_0="touch $tmp/triggered" \
    "$bin" --read-only --render "$tmp/index.png" "$repo"
test ! -e "$tmp/foreign" && test ! -e "$tmp/triggered"
test "$(cat "$tmp/target")" = unchanged
printf '*.ts filter=hostile\n' > "$repo/.gitattributes"
fixture_git config filter.hostile.clean "touch $tmp/triggered"
# Reading works with the filter switched off. It must never start.
"$bin" --read-only --render "$tmp/filter.png" "$repo"
test -s "$tmp/filter.png"
test ! -e "$tmp/triggered"
