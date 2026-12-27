<div align="center">

<img src="app/assets/bloodline.png" width="112" alt="Bloodline app icon">

# Bloodline

**A desktop Git client that shows you what will happen before it happens.**

Native, small and fast. Written entirely in [Blood](https://github.com/anomalyco/blood).

[See it](#your-history-in-orbit) · [Why another Git client](#why-another-git-client) · [Build it](#build-it) · [Guide](docs/GUIDE.md) · [Architecture](docs/ARCHITECTURE.md)

</div>

<img src="docs/images/history.webp" alt="The Bloodline window in Crimson. Branches and a small calendar of ruby tiles on the left, and a commit graph with coloured lines, author portraits, and branch labels after each message. A dashed amber ring at the top stands for uncommitted changes.">

Your place is the filled branch label. A dashed ring above it means you have changes to commit.

## Your history, in Orbit

Press **3D** and the graph becomes something you can walk around. Every bead is a commit, bigger when it changed more. Press **R** to watch the project grow from its first loaded commit.

<img src="docs/images/orbit-replay.webp" alt="An animation of Orbit. Glowing red, blue, purple and orange tubes grow from left to right as commits appear, branch away and merge back.">

It isn't only for show. Pick a merge and trace its parents, and everything that didn't lead there fades away.

<img src="docs/images/orbit.webp" alt="Orbit with a merge selected. The two histories that led to it glow, and later commits are dimmed.">

## Merge or rebase? Look at both

Most clients ask you to choose, then show you the result. Bloodline tries merge, rebase and squash in the background, without touching your files, and draws all three next to the history you have now. It tells you if any of them would conflict, and whether you end up with the same files. Pick one, and your commits slide into their new places.

<img src="docs/images/merge.webp" alt="A dialog titled Merge main into feature/soil-moisture. Next to a panel named Now are three cards: Keep both histories, Make one straight history, and Bring it in as one commit. Each lists the commits as they would end up, reports no overlapping changes, and says what it adds or rewrites.">

Before anything changes, you see the exact Git command, the graph before and after, and every file it touches.

<img src="docs/images/preview.webp" alt="The review of a merge. The resulting commit graph is on the left, the card for the chosen outcome in the middle, and the exact Git command and changed files on the right.">

## Rebase without holding your breath

Drag commits into order. Squash, reword, drop, or pause halfway to check something. The history on the left redraws after every edit, and nothing has run yet.

<img src="docs/images/rebase.webp" alt="Rebase studio. A list of four commits with actions such as pick, edit, reword, squash, fixup, drop and pause. On the left, the three commits that will result.">

## Stage exactly the lines you mean

Tick lines on either side of the diff, or drag down to take several. Changed words are marked inside each line.

<img src="docs/images/lines.webp" alt="A side-by-side diff with a checkbox on each changed line. Six of nine lines are selected, and a button says Stage 6 lines.">

## Find any line, now or in the past

Search every file as it is today, or every change ever made to it.

<img src="docs/images/search.webp" alt="A search for the word rain, with twelve matching lines grouped by file and the word highlighted in each.">

## Three moods

The pictures above use **Crimson**, with ruby tiles for the days you committed. There are two more.

<table>
<tr>
<td width="50%"><img src="docs/images/violet.webp" alt="The Violet theme, dark blue-grey with soft violet accents."></td>
<td width="50%"><img src="docs/images/light.webp" alt="The Light theme."></td>
</tr>
<tr>
<td align="center"><b>Violet</b>, the default</td>
<td align="center"><b>Light</b></td>
</tr>
</table>

## Why another Git client

**It shows its work.** Actions that change your repository are planned first. You see the command and the outcome, and Bloodline checks that nothing moved in the meantime before it runs. Many local actions can be undone from the timeline. Where one can't, the preview says so.

**It's small.** The app is a single 6.8 MB program. No browser engine, no background service.

**It's quick.** On an Apple silicon Mac, a repository with 100,000 commits is on screen in 2.7 seconds using 94 MB of memory. Scrolling through it takes about 5 ms per frame, inside the 8.3 ms that a 120 Hz display allows.[^speed]

**It stays on your machine.** There is no account and no telemetry. It uses the Git you already have, and contacts a server only for the things you ask of it or switch on, such as fetching.

[^speed]: Measured with `scripts/scale.sh` on a generated repository, drawing offscreen on a busy machine. Your numbers will differ.

<details>
<summary><b>Everything else it does</b></summary>

<br>

| | |
| --- | --- |
| **Everyday** | Commit, amend, stash, branches, tags, worktrees, submodules, Git LFS, reflog |
| **Reading** | Blame, file history, compare any two points, image comparison with a swipe or blend |
| **Fixing** | Conflict editor, bisect, undo and redo timeline, reword and reorder recent commits |
| **Together** | Pull requests on GitHub, GitLab, Bitbucket and Azure DevOps, with review notes and discussions |
| **Your way** | Built-in terminal, custom commands, remappable shortcuts, command palette, reduced motion, high contrast, a mostly Portuguese interface |
| **AI, if you want it** | Commit messages and reviews from Ollama or any OpenAI-compatible server. You see the exact text before it is sent, and files that look like secrets are held back |
| **Scripts and agents** | `gg`, a command-line tool with JSON output, and a read-only MCP server |

The [guide](docs/GUIDE.md) covers each one.

</details>

## Build it

There are no downloads yet. On a Mac with Apple silicon, macOS 15 or later and the Xcode Command Line Tools, install [Blood 0.0.23](https://github.com/anomalyco/blood/releases/tag/v0.0.23) and run:

```sh
git clone https://github.com/bernaferrari/bloodline.git
cd bloodline
./scripts/package-mac.sh
open out/Bloodline.app
```

To look around without any risk, open a repository in read-only mode:

```sh
blood run -- --read-only /path/to/repository
```

## Where it stands

Bloodline is a preview. It is used and tested on Apple silicon Macs. The code also builds for Linux and Windows, but those versions have had little real use, and the built-in terminal doesn't work on Windows. Sign-in, AI providers and hosted reviews have had less testing than local Git.

Only open repositories you trust, since Git itself can run hooks and filters that a repository asks for.

Bloodline grew out of Git Lizard, an earlier client, which is where the gecko and a few folder names come from.

## Under the hood

Bloodline is about 37,000 lines of Blood, tests included, in layers that don't reach into each other: pure logic in `core/`, Git in `git/`, drawing in `views/`. A script enforces it. If you want to read the code or add to it, start with [the architecture page](docs/ARCHITECTURE.md).

The pictures here are drawn by the app itself from [an invented repository](app/scripts/demo.py). Only the window frame is added.

## License

[MIT](LICENSE)
