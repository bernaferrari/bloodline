# Architecture

How the code is organised, how to add to it, and where its limits are. User features are in the [guide](GUIDE.md).

Every path and command on this page is relative to the `app/` folder.

## Ownership and data flow

| Boundary | Responsibility |
| --- | --- |
| `core/` | Pure data, lane geometry, calendar, filters, split alignment, patch selection, workspace, stack metadata and recovery rules |
| `git/process.blood`, `git/policy.blood` | The only Git process adapter, environment policy, budgets, cancellation, canonical directories and lock |
| `git/read.blood`, `git/history.blood`, `git/index.blood`, `git/parse.blood`, `git/path_bytes.blood`, `git/visual.blood` | NUL-delimited protocol parsing, snapshots, object inspection, paged queries |
| `git/write.blood`, `git/operations.blood` | Closed actions, preconditions, command builders, review evidence and revalidation |
| `git/integration.blood`, `git/preview.blood`, `git/cherry.blood`, `git/replay.blood`, `git/resolution.blood`, `git/transport.blood`, `git/reviews.blood` | Domain-specific plans and isolated trials |
| `git/account.blood`, `core/providers.blood` | Credential flows and provider routing |
| `core/summary.blood`, `views/summary.blood` | Deterministic patch statistics, source identifiers and file navigation |
| `core/automation.blood`, `git/requests.blood`, `cli/requests.blood` | Typed request validation, durable review decisions and submission-only adapters |
| `git/series.blood`, `git/group.blood` | Stack replay, ref transactions, ordered locks and rollback |
| `git/timeline.blood` | Intent before execution, pinned snapshots, receipts, recovery and restart reconciliation |
| `jobs.blood`, `media.blood` | Worker request/reply protocol, typed failures, cancellation, off-thread image decoding and window-owned textures |
| `state.blood`, `replies.blood`, `commands.blood`, `bindings.blood`, `navigation.blood`, `changes.blood`, `tabs.blood`, `draft.blood`, `graph_search.blood`, `integration.blood` | Message reduction, selection, navigation, forms and modal state |
| `core/outcome_rows.blood`, `views/result_history.blood` | Render first-parent cherry-pick outcomes and the live rebase draft from typed data. |
| `git/desktop_tools.blood`, `desktop.blood` | Launch independent windows, TextEdit and FileMerge through Blood processes. Register Orbit’s material with Blood UI. |
| `git/branches.blood`, `core/branch_preview.blood` | Read two pinned histories and explain why a rebase is unavailable. |
| `core/outcome_stage.blood`, `views/outcome_picker.blood` | Turn those histories into rows for merge, rebase and squash, and draw the dialog that compares them. |
| `core/future.blood`, `views/live_history.blood`, `views/outcomes.blood` | Project reviewed actions onto loaded history and display the current and expected graph. Projected rows never become action targets. |
| `core/bloodline.blood`, `git/impact.blood`, `bloodline.blood`, `views/bloodline.blood`, `views/glass.blood` | 3D projection and ancestry, camera and playback state, scene controls and Metal material |
| `views/` | Native presentation, stable keys, focus, hit targets and input routing |
| `core/code.blood`, `git/code.blood`, `code.blood`, `views/code.blood` | Search file contents and history |
| `sheet.blood`, `views/sheet.blood` | The shared large sheet. A new one adds a `Sheet` case, its size, its view and its first field |
| `browse.blood`, `git/browse.blood`, `core/insights.blood`, `git/insights.blood`, `insights.blood` | Tag and reflog browsers, repository statistics |
| `core/custom.blood`, `git/custom.blood`, `custom.blood` | User commands: placeholders become separate arguments, never a shell string |
| `core/issues.blood`, `git/issues.blood`, `issues.blood` | Issue keys, tracker addresses, GitHub issue search |
| `core/assist.blood`, `git/assist.blood`, `assist.blood` | Held-back files, redaction, the exact request, the key in the credential helper, strict answers |
| `background.blood`, `views/gecko.blood` | Timed fetch and the calendar chameleon |
| `start.blood`, `views/start.blood`, `views/empty.blood` | Opening, cloning and creating a repository, and what an empty one shows |
| `core/said.blood` | Git commands in plain words for Activity |
| `core/terminal.blood`, `git/terminal.blood`, `terminal.blood`, `views/terminal.blood` | Screen emulator without I/O, the shell thread, panel state, the drawn grid |
| `main.blood`, `storage.blood` | Host lifetime, clipboard, picker, background Git worker and separate session writer |
| `cli/` | Terminal interface, JSON schemas and MCP session protocol |

One request may be running and one newer request may replace the pending selection. A monotonically increasing ticket rejects stale replies. A read observes cancellation between subprocess reads. Writes take a nonblocking lock in the common Git directory. Linked worktrees share that lock. Git clients outside Blood do not participate, so the executor reconstructs and compares the full reviewed plan while locked. A displayed command is never parsed back into arguments.

Index and ref receipts live under the worktree Git directory in `lizard-blood-v1.json`. Recovery objects live under `refs/lizard/safety/`. These refs retain objects after branch deletion and are not pruned automatically. The timeline has a 4 MiB limit and stops writes on corruption or exhaustion. The private user directory `~/.git-lizard-blood` stores plaintext drafts and tabs. Session writes check the previous version under a lock. Independent tab changes merge across windows. Conflicting edits to one tab pause saving. An invalid session file is never replaced automatically. Trust is never persisted.

### Extend a workflow

For a read, start with a disposable fixture. Add a `core.Target` case for patch-like output or a typed `Task` and `Outcome` for another result shape. Build argv exclusively in the Git adapter. Handle a new result in `App.accept` after the ticket check. Exercise the reducer and a pointer or keyboard interaction in `state_tests.blood`.

For a write, follow `Action.Hunk` for an index mutation or `Operation.Switch` for a workflow. Define the input shape, title, eligibility, arguments, evidence, recovery scope and tests together. Include every path, ref, session and index identity that can change the effect. Test read-only refusal, stale data, double confirmation, failure, restart and post-success refresh. Operations with broad effects must remain explicit manual recovery boundaries unless their restoration is independently proven.

### Extend the interface

Build views from the helpers in `views/kit.blood` instead of styling controls in place. `button(..., true)` is the solid primary fill and marks the one next step in a view. Use `toggle` for a selected choice, `quiet` for secondary actions, `action` for an icon with a label, and `input` or `search_box` for text. A `search_box` adds a `box` level to the focus path, so update the matching key in `views/shell.blood`.

Attach `v.on_input` right after its node closes. Blood sends the wheel to the nearest input handler only, so a row with a handler must end in `scrolled(travel,e)` or its list stops scrolling under the pointer. `interaction_tests.blood` covers each list.

Views name the color constants in the kit. `views/theme.blood` swaps them after layout, so a new constant needs a value for Light and Crimson. Canvases read `colors(a)` instead. Row and header heights live in `navigation.blood` and drive scrolling as well as layout. After moving a control, update the pixel positions in `scripts/button-spacing.swift` and `scripts/graph-render.swift`. Check a view with `lizard --view NAME --render OUT.png REPO`, including `light`, `light-changes` and `light-detail`.

### Limits

History starts at 200 commits and adds 400 per page. Git walks with an offset and an identity check, while graph lanes carry forward. Branches follow a single center-to-center curve with vertical tangents at the nodes. The portrait ring and the solid branch line share one stroke width. The graph displays six lanes and uses a chevron for hidden commits. Above 4,096 lanes the graph falls back to flat geometry. Ref queries request up to 2,000 tips, and up to 100 entries each for stashes, file history and reflog. The desktop separates additions and deletions on rename. On Unix, non-UTF-8 Git paths use an escaped Bytes label. Whole-file previews, staging and unstaging preserve the original bytes. Partial edits and the conflict editor require UTF-8 paths. Inline conflict editing accepts up to 250 lines and 64 KiB. Previews over 5,000 displayed lines cannot be applied. Captured Git output is limited to 8 MiB per subprocess. Local commands have a 15-second budget and network commands have a 120-second budget. On macOS the initial Git folder lookup allows 45 seconds for a privacy prompt. If it times out, check folder access and use **Retry** or **Choose folder**. Refresh after external edits.

## App icon

[The editable SVG](../app/assets/bloodline.svg) is the source for all three desktop targets. The macOS packager builds the ICNS from the PNG. To regenerate the PNG and Windows ICO locally, run

```sh
tools="$(mktemp -d)"
npm install --prefix "$tools" --no-fund --no-audit @resvg/resvg-js@2.6.2
NODE_PATH="$tools/node_modules" node scripts/icons.cjs
```

The bundle identifier, existing session directory, CLI name and executable paths are preserved for upgrades.

## Verification

```sh
./scripts/check.sh            # layer rules, every test, lint, optimised build
./scripts/smoke.sh            # renders each view from a throwaway repository
./scripts/scale.sh            # 100,000 commits: first frame, memory, scrolling
./scripts/package-mac.sh      # builds out/Bloodline.app
./scripts/launch-services.sh  # opens the packaged app through macOS
node scripts/requests.mjs out/gg
node scripts/tasks.mjs out/gg
```

The smoke and launch checks target macOS. On Windows, run `python scripts/scale.py`. Offscreen renders do not test the real window, accessibility or input, so try interactive changes in the app as well. A view can be captured with `out/lizard --view NAME --render OUT.png REPOSITORY`. The names are in `main.blood`.

### Pictures in the README

`scripts/demo.py` builds the invented orchard repository. The app renders each view from it, and `scripts/pictures.mjs` adds the window buttons, rounded corners and shadow. For the replay, render `--view bloodline-replay --frame N` for each N and join the frames.

### Cross-building a Windows preview on Apple silicon

The Windows CI job uses the pinned Blood compiler directly on Windows. To check linking locally with the same Blood sources, use the [LLVM-MinGW UCRT distribution](https://github.com/mstorsjo/llvm-mingw/releases/download/20261215/llvm-mingw-20261215-ucrt-macos-universal.tar.xz) with SHA-256 `b4351e7d29b9b0a706802a29e9006b0c617e06608d8d781d521d463c783bf46c` and a Clang that accepts Blood’s emitted LLVM IR. Run these commands in the repository’s `blood/` directory.

```sh
npm install --ignore-scripts --no-save --prefix out/icon-tools resedit@1.7.2
LLVM_MINGW=/absolute/path/to/unpacked-llvm-mingw \
  BLOOD_IR_CLANG=/opt/homebrew/opt/llvm/bin/clang ./scripts/cross-windows.sh
(cd out && shasum -a 256 -c windows.zip.sha256)
```

The cross-build uses a temporary copy of one MinGW header to match the D3D12 calling convention in the pinned host. It targets x86-64-v3 and packages the GUI and console executables separately inside the same ZIP. It requires Git for Windows at `C:\Program Files\Git`. Validate the desktop on a native Windows host before distribution.
