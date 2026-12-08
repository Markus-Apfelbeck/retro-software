# bas5100: a host interpreter for the BASIC of CHESS 5100

`bas5100.py` runs the subset of IBM 5100 BASIC that CHESS 5100 uses (LET with several targets and STR(), IF ...
THEN, GOTO/GOSUB including ON, FOR/NEXT, DIM, READ, MAT READ, DATA, PRINT, INPUT, STOP). It counts every statement
executed. It exists to make the edit-test loop short (perft to depth 3 in seconds instead of hours). It is not a
5100 BASIC: numbers are binary floats, and the emulator with IBM's ROS is the authority for every result published
here.

- `perft_host.py PROGRAM [DEPTH]`: perft of seven positions against python-chess (needs `python-chess`).
- `tactics_host.py PROGRAM [LEVELS]`: tactical positions.
- `fen2setup.py FEN`: the set-up input lines of the test build for a FEN position.
