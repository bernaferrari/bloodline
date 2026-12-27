#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

# Keep process access at one adapter and all I/O out of rendering and core.
reject() {
    pattern=$1
    shift
    if grep -En "$pattern" "$@"; then
        echo 'Unexpected dependency. See the ownership table in README.md.' >&2
        exit 1
    fi
}
reject 'lizard\.git\.|ui\.|std\.(os|sys|tasks)\.' core/*.blood
reject 'ui\.' git/*.blood
reject 'lizard\.git\.|std\.sys\.' state.blood replies.blood commands.blood tabs.blood bindings.blood navigation.blood branch_navigation.blood workspace_navigation.blood patch_files.blood inspector_reads.blood changes.blood draft.blood integration.blood bloodline.blood code.blood background.blood custom.blood sheet.blood browse.blood insights.blood issues.blood assist.blood climb.blood terminal.blood views/*.blood
for source in *.blood git/*.blood cli/*.blood; do
    case "$source" in git/process.blood) continue ;; esac
    reject 'std\.sys\.(command|spawn_io|Process\.run)' "$source"
done
reject 'lizard\.git\.(execute|plan|create|review_list)\(' cli/*.blood

blood pkg fetch
# Multi-repository rollback runs many real Git processes alongside the other fixtures.
blood test --timeout='lizard.git.cherry-pick conflicts reopen safely and guard unrelated work before continue or abort=120' --timeout='lizard.git.group order, lock contention and later ref failure roll back earlier repositories=90' --timeout='lizard.git.submodule network review adds clones fetches and previews a separate update against isolated Git=90'
blood check
blood lint
mkdir -p out
blood build -o out/lizard
blood build lizard.cli.main -o out/gg
