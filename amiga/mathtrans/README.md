# mathtrans.library

A version of the Amiga's `mathtrans.library` written anew: seventeen functions such as sine, logarithm, power and square
root for numbers in Motorola's fast floating point format (FFP). Programs that use these functions do not start without
the library, and it is not in the Amiga's ROM.

**This is the project's own version, written from public descriptions.** It contains no code of the library that
Commodore shipped with Workbench, and that library's code was not read or disassembled. Both were run with the same
arguments to compare the results.

## Use

Copy `mathtrans.library` to the drawer `Libs` of the floppy. It needs a 68020 or better and no floating-point unit.
Programs open it as before; it names itself version 37.2.

## What it gives

- **Results** are the nearest number the format can hold. `tests/accuracy.c` compares each function with quadruple
  precision; the build runs it with 200,000 arguments a function, and in that run every result is the nearest one.
- **Differences:** the library of the Workbench disk often gives other last digits, so a program may show slightly other
  figures. Far outside the usual range, such as the sine of a very large number, the two can differ widely.
- **Speed:** a call takes about four to six times as long as with the library of the Workbench disk (measured on an
  emulated 68040 at 25 MHz for nine of the functions). It was written for exact results, not for speed.
- **Registers:** a caller finds every register but D0 unchanged.

## How it works

The functions use whole numbers only. Inside, a number has 64 binary digits, and it is rounded once, at the end, to the
24 of the format. The series are the textbook ones. `constants.py` computes their constants and writes `constants.h`.
`start.s` is the frame that makes a library of the code.

## Build

`sh amiga/build.sh`, see [the folder above](../README.md#build).

## Sources

- *Amiga ROM Kernel Reference Manual: Libraries*, 3rd ed. (Addison-Wesley, 1992): the number format, the functions, the
  registers, and how a library is built
- *Amiga ROM Kernel Reference Manual: Includes and Autodocs*, 3rd ed. (Addison-Wesley, 1991), "mathtrans.library"
- M. Abramowitz and I. A. Stegun, *Handbook of Mathematical Functions* (National Bureau of Standards, 1964), 4.1–4.6
- D. E. Knuth, *The Art of Computer Programming*, vol. 2, 4.3.1, for the division

MIT licence, see [`LICENSE`](../../LICENSE).
