# Changelog

## 9 Dec 2026: imported into retro-software

- CHESS2200 and CHESS2200-2026, their sources, tools, cassette images, and the porting and optimization notes
  (pull request #10).
- `PORTING.md` states the fault of the clock handler exactly: BETA and ALPHA take effect only at the next
  instruction's cycle 0, so the handler waits one instruction before it uses H:L (pull request #11).

## 12 Dec 2026

- `build.sh` checks its products against `build/SHA256SUMS`; the joined sources and listings it writes are ignored
  by git.
