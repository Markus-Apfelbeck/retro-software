# 8008 Basic: harness tests

Each `*.keys` file is a key script for the 8008 Basic machine's headless harness, `micral-run` (part of
the project's emulator, not in this repository; machine contract §8). The matching `*.screen` is the screen that run produces: 16 rows of the
replica display card. Recorded 7 Dec 2026; CC0.

```
micral-run ../build/8008basic.bin --keys-file let-print.keys --until-idle 10000 --screen out.screen
cmp out.screen let-print.screen
```
