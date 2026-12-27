# Contributing

This repository is open for collaboration. Corrections, reports from real machines, ideas for the chess engines, new
tests and better explanations are all welcome. No contribution is too small.

A first contribution can come from [`GOOD-FIRST-TASKS.md`](GOOD-FIRST-TASKS.md). How a change to a chess engine is
tried and judged is described in [`METHOD.md`](METHOD.md). Everybody taking part follows the
[code of conduct](CODE_OF_CONDUCT.md).

## Ways to help

| Way | Where to begin |
|---|---|
| Report that a program works, or does not work, on a real machine | the issue form *Report from a real machine* |
| Report a fault | the issue form *Fault* |
| Propose a change to a chess engine | [`METHOD.md`](METHOD.md), then the issue form *Engine idea* |
| Correct or improve a text | a pull request, without an issue |
| Add a new program for an old machine | an issue first, so that its place and its tools can be agreed |

For anything that takes more than an evening, an issue before the work avoids doing it twice.

## From a fresh clone to a pull request

The commands are for Linux, the system the automatic checks use. Reports about macOS and Windows (with WSL) are useful.

1. **Fork** the repository on GitHub and clone the fork:

   ```
   git clone https://github.com/YOUR-NAME/retro-software.git
   cd retro-software
   git switch -c short-name-of-the-change
   ```

2. **Install the tools of one folder.** Nobody needs all of them. Each `build.sh` names its own tools in its first
   lines; the full list is in the [README](README.md#repository-layout). LEO, the 6502 chess engine, needs Python 3 and
   the assembler ACME 0.97, which Debian and Ubuntu offer as the package `acme`.

3. **Build before changing anything.** This shows that the tools are right:

   ```
   sh leo/build.sh
   ```

   It takes a few seconds and ends with `LEO: every profile assembles to its signature`. For another folder, use that
   folder's `build.sh`.

4. **Make the change,** one subject at a time.

5. **Build again** and run the tests of the folder. `git status` must show only files that were meant to change.

6. **Commit, push to the fork and open a pull request.** The form asks what was changed, why, and how it was checked.

The automatic checks build every machine's programs from their sources and compare them with the published images. For
a first contribution a maintainer may have to start them, so a short wait is normal.

## What a change has to keep

- **Published images stay as they are.** The builds reproduce every released tape, disk and cartridge byte for byte; the
  few exceptions are named in the README of the program. A change to a shared source must leave older versions
  unchanged. In the engines a new rule is therefore a switch that is off by default. If a checksum differs after a
  change that was not meant to alter a program, the change is at fault, not the checksum.
- **No ROMs, no manufacturer software, no scans, no copied code.** The exceptions and the way a program asks for a ROM
  are described in the [README](README.md#roms-and-copyrighted-material).
- **The source of everything is named.** Text, data, tables, pictures or code from elsewhere need an entry in the
  program's `NOTICE` or `PROVENANCE`, with the owner, the source and the licence.
- **Other chess programs are only played, not read.** Test games against other programs use them as they are, through
  their screen, keyboard or official interface, and under their own terms. A program without a free licence is never
  attached to an issue or a pull request.
- **Claims are measured.** "Stronger" needs games, their number and an interval ([`METHOD.md`](METHOD.md)). "Faster" needs
  counted clocks on the same positions. "Works on the real machine" needs somebody who has seen it there.

## Style

- Texts are in plain English, in short sentences, and explain a technical term at its first use.
- Code follows the file it is in. A comment says why something is done, and what was tried and failed, if that saves
  the next reader the same way.
- A commit has one subject. Its first line says where and what, for example
  `leo: the exchange count sees a pinned knight`.
- A change that a user can notice gets a line in the program's `CHANGELOG.md`.

## Licence of contributions

Code is contributed under the MIT Licence, documentation under CC BY 4.0, recorded test vectors under CC0, as described
in the [README](README.md#licence). Opening a pull request states that its author has the right to contribute the
content under these terms. Authors keep their copyright. Some engines descend from Peter Jennings' MicroChess (1976);
its notice in their `LICENSE` files stays.

Tools that write code or text, AI assistants among them, may be used. The person who opens the pull request takes
responsibility for the content, has understood it and has checked it.

## Review

A maintainer reads each pull request and may ask for changes. A change to a chess engine is merged after it has passed
the steps in [`METHOD.md`](METHOD.md); the last ones are run by a maintainer. A change that did not make the engine
stronger is still useful: its result is recorded, so that nobody has to try it again.

A release is a decision of its own. A merged change comes out with a later version of the program.
