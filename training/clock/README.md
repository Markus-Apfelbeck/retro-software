# A model of the 68000's clocks

A rule that prunes moves saves nodes and costs time at the node that prunes. Two settings of an engine can therefore not be compared at equal nodes, and a match on an
exact model of the processor takes days. This model counts the work a search does on a modern computer and says what it would have cost on the 68000.

    clocks = SUM (how often a kind of work was done) x (its weight)

`weights-68000.json` holds the fourteen weights, in the order of the counters in [`willi/c/search.c`](../../willi/c/search.c):

| No. | Counter | Counts | Clocks each |
|---:|---|---|---:|
| 0 | `W_MAIN` | nodes of the main search | 2,652 |
| 1 | `W_MEVAL` | evaluations there | 806 |
| 2 | `W_GENCAP` | times captures were made | 15,769 |
| 3 | `W_GENQUIET` | times quiet moves were made | 0 |
| 4 | `W_QUIETS` | quiet moves made | 2,229 |
| 5 | `W_MOVES` | moves looked at | 0 |
| 6 | `W_THREATS` | maps of threats | 0 |
| 7 | `W_ENPRISE` | searches for men that hang | 9,678 |
| 8 | `W_EVASIONS` | times moves out of check were made | 38,213 |
| 9 | `W_QS` | nodes of the quiescence search | 0 |
| 10 | `W_QEVAL` | evaluations there | 13,463 |
| 11 | `W_QGEN` | times captures were made there | 2,401 |
| 12 | `W_QCAPS` | captures made there | 1,841 |
| 13 | `W_QCHECK` | times all moves were made there because the king stood in check | 7,375 |

The weights were fitted to searches on an exact model of the 68000. A weight of 0 does not mean that the work is free: the fit gave its time to work that always comes
with it. A single weight is therefore not the price of a routine.

## Use

    cd willi
    cc -O2 -std=gnu99 -DWILLI_TUNE -DWILLI_CLOCKS -Ic -o willi-clocks c/*.c uci/*.c -lm

This build has the options `W_0` to `W_13` for the weights, `T_SHOW` (the counts after each search, `info string nodes N work ...`) and `T_CLK`: with `T_CLK` set to
1,000, `go nodes N` allows N thousand clocks. Two settings then get the same modelled time, and not the same nodes.

## What it cannot say

- **It knows work by kind.** It does not see a routine that became faster, nor new code without a counter. The real clocks a node of both programs, from an exact model of
  the processor, then have to correct the limit.
- **It belongs to one engine.** For another engine or processor the counters and weights must be made anew.
- **It is no substitute for the last test.** A change is released only after its real clocks have been measured.
