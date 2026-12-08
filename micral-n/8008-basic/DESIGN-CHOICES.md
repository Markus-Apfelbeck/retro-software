# 8008 Basic: the design choices of the replica

The report (A. C. Weaver, M. H. Tindall, R. L. Danielson, *A BASIC language interpreter for the Intel 8008
microprocessor*, UIUCDCS-R-74-658, University of Illinois, June 1974) describes the language, the editor, the
parser's tables and the stacks, but not every detail, and none of its code survives. This file lists every point where
the replica had to decide, with the report page it relates to. Page numbers are the report's printed ones.

"The machine contract" is the description of the emulated Micral N in its 8008 Basic configuration: memory map, ports,
the replica display card and keyboard (`MACHINE-CONTRACT.md` of the machine, version 1.1).

## 1. Memory and machine

| # | Point | Report | Choice |
|---|---|---|---|
| 1 | Memory map | p. 5: the user area is 14K to 16K−1 | The original floating point package at its own addresses, 0200–17DD hex (with its workspace); 8008 Basic's code below it, in five of its unused ranges (08A8–08FF, 0C1F–0D01, 0D63–0D6A, 16EE–16FF, see FP-INTERFACE.md) and from 1802 to 34E6 (17DE–1801 hold no code: the package's output defect reads them, #56), and in the spare bytes of the restart entries; three RAM pages at 13.25K–14K−1 (work variables, the stacks, the symbol table); the user area 14K–16K−1, holding the program page and the data page from its bottom and the arrays from its top. The free user area holds end-of-line codes, which the display shows as empty rows. |
| 2 | Display | pp. 1, 5, 7: a 2K buffer shown continuously; RUN switches the display base | The replica display card of the machine contract, §6.1: it draws the memory from a base address, 16 rows of 64 columns (contract version 1.1), ends a row at the end-of-line code and draws keyword codes as their text. The editor keeps the cursor within the 16 rows: when it would leave the screen downwards the base moves so that it is on the 11th row. |
| 3 | Scroll keys | p. 4: scroll 1 or 8 lines | They move the display base by 1 or 8 lines, a whole or half a 16-row screen (contract 1.1); the display then stays until the cursor moves. |
| 4 | Keyboard | pp. 2, 4–8: single keys for the keywords and commands | The key codes of the machine contract, §6.2: the token codes of pp. 15–16 for the keyword keys, 260–312 octal for the commands. Lower-case letters are stored as capitals. |
| 5 | Relational characters | p. 2: `<`, `<=` … are single keys | The keys, and also the ASCII characters `=`, `<`, `>`, `#` and the pairs `<=`, `>=`, `<>` (an extension, so that a plain keyboard can be used; `=` also serves LET). The text keeps the characters as typed. |
| 6 | Markers | p. 5: `[` and `]` | Codes 250 (beginning of text, both pages) and 251 octal (end of memory), from the range the machine contract reserves for markers (247–257 octal, drawn as nothing). 247 octal starts an error-message line. |
| 7 | Initial screen | p. 5: `[@!!!…![!!!…!]` | As printed: the cursor, then 16 empty lines on each page. |
| 8 | Interrupts | p. 7: polling | None. The keyboard is polled; RUN polls it after every line (contract §5). |

## 2. The editor and the operating system

| # | Point | Report | Choice |
|---|---|---|---|
| 9 | The cursor | p. 4: `@`, left of the next character | A stored `@` character. Typing `@` is refused. |
| 10 | Insert, delete, replace | p. 4 | A typed character is inserted before the cursor. DELETE CHARACTER removes the character after the cursor. REPLACE makes the next typed character replace the one after the cursor. DELETE LINE removes the cursor's line; the cursor stays at the start of what was the next line. Markers cannot be deleted or passed by the arrows. |
| 11 | Power-on mode | p. 7: BASIC and TEXT modes | BASIC mode. |
| 12 | Which lines are parsed | pp. 6, 13: parse when the cursor passes an end of line to the right, unparse to the left | All lines before the cursor's line are in effect (parsed); the cursor's line and those after it are not. A blank line and an error-message line are never parsed. A line followed by an error message is not in effect: passing it rightwards parses it again (and removes the message if it is now correct); passing it leftwards does not unparse it. |
| 13 | A line that fails to parse | p. 13 | It is unparsed up to the token where the error was found, so that the part already parsed (a FOR pushed, an array defined) has no effect. |
| 14 | Error messages | pp. 7–8: "a message describing the error is inserted on a line following the one in which the error was detected, and the cursor is inserted ... at the spot nearest the error" | The message line is `ERROR n TEXT` after a marker; the texts are the replica's and short, to fit the 14 K (`src/05-low.asm`); keyword codes in them print as their words. The cursor goes to the start of the token where the error was found. A new error replaces an old message under the same line. |
| 15 | Error numbers | appendix C: err 1–17 | As in the diagrams; err 10 does not occur in them and has no use. Run-time errors are numbered from 18 (§6). |
| 16 | After a run-time error | p. 7: back to the program page | The program page is shown, the message inserted, and the lines before the error's line are parsed again to restore the parse state (FOR nesting, defined arrays and functions). |
| 17 | RUN | p. 7: "initializes all of the interpreter variables", the display to the data page | The symbol table, the stacks and the array heap are cleared. The data page is cleared and the cursor put on it; output is inserted at the cursor. |
| 18 | End of a run | p. 7: "Normal termination leaves OS in the BASIC (syntax checking) mode" | STOP, END and running past the last line end the run alike. The data page stays on the screen with the cursor at its end; the parse state of the program page is built again. |
| 19 | Full memory during output | p. 3: "user 'output page' memory management" | The data page's first line is removed to make room; if the data page has no complete line, error 23. |
| 20 | Immediate statements | p. 8 | Only on the data page. EXECUTE IMMEDIATE parses and executes the line holding the cursor, starting at state ST1 (no sequence number); output goes after it. A transfer (GOTO, GOSUB, a true IF) sets the point where RESTART continues. |
| 21 | The stopped program | p. 8: the program may not be modified "unless he leaves the immediately executable mode" | While RESTART is possible, the program page cannot be changed and no line is parsed or unparsed. The BASIC and TEXT keys leave the stopped state. |
| 22 | PROGRAM PAGE, DATA PAGE | p. 7 | The cursor moves to the other page: back to where it was on the program page, or to the data page after its last non-empty line. |
| 23 | STOP IMMEDIATE during INPUT | p. 7 | The run stops; RESTART asks for the input again. |

## 3. The syntax analyser (appendices B and C)

| # | Point | Report | Choice |
|---|---|---|---|
| 24 | Table layout | pp. 27–30 | The four entry types as described. HEADER: TYPE in bits 7–6, QUAN in 5–2, FAIL in 1–0. CONTROL: the three bytes in the printed field order. The end-of-branch bit is always 1: the one branch with two conditions (ST1: "SYMB = rswd", then "SEM = …") is an epsilon move to a state 48 that tests SEM. |
| 25 | Consuming a token | p. 26 ("reparse"), diagrams | A branch that tests a token consumes it unless its CONTROL has the epsilon bit; the bit is set where the next state must see the same token: every branch marked "reparse", and the end of line that closes a statement (the "pop reparse" branches). A token is read only when a state tests one (lazy). |
| 26 | SEM tests | pp. 15–17 | A SEM test fails for a name, an array, a function name and a number: their SEM is a displacement or nothing, which could equal a code (the displacements 136 and 144 equal TO and END). |
| 27 | The special cases | p. 29, p. 36 | 1 (EXPRFCN): EXECUTE mode; it moves the lexical pointer to the function's formula. 2 (OPER): a right parenthesis while the parser stack's top is OPER, i.e. one that closes a parenthesis of the formula itself. 3 (OPER): the parser stack's top is not OPER, i.e. the formula may end; otherwise a right parenthesis is missing (err 15). |
| 28 | Mode bits | p. 13, p. 30 | As in the diagrams' u, p, e letters, except e38 (a function used in a formula), which also runs in PARSE mode, so that "function definition before use" (p. 12) is checked while typing. |
| 29 | Error numbers without a diagram entry | appendix C | NEXT1 and DEF1, DEF5 show no error branch: err 4, 15 and 6 are used. |

## 4. Expressions

| # | Point | Report | Choice |
|---|---|---|---|
| 30 | Precedence | p. 16 (F and G), p. 22 (BNF) | The F and G values of the token table, except two. The table prints F 12, G 13 for the relational operators and F 11, G 10 for ↑; with those, `A+1 < B` would compare `1 < B`, and `2*3↑2` would be 36, against the grammar of appendix A (`<Boolean> ::= <expression> <relative> <expression>`; `<primary> ::= <primary> ↑ <operand>`). The replica follows the grammar: relations F 7, G 6; ↑ F 14, G 13. |
| 31 | Unary operators | p. 23: `<unary> ::= + | - | NOT` | Unary minus is stacked with the F of its class (9), NOT with its own (12); unary plus is dropped. |
| 32 | Truth values | p. 2: Boolean operators | A relation gives 1 or 0. NOT, AND and OR treat any value other than zero as true and give 1 or 0. |
| 33 | Where operators are applied | p. 11 | An operator is applied when a lower-precedence one arrives (e42), and the rest when the formula ends, by the routine that uses its value. Markers on the operator stack (F = 0) separate nested formulas: a left parenthesis, an array's subscripts, a function's argument and formula. |
| 34 | Call depth | (8008: seven levels; the package's functions need all seven) | SYNA is entered by a jump with its continuation in RAM, and calls the semantic routines through SROUT, which returns to SC5 by a jump; APPLY is entered by a jump with its continuation in RAM. The routines whose formulas may call the package's functions (e3 e6 e9 e10 e11 e19-e22 e25 e27 e28 e39-e42) are entered by a jump and end by jumping to SC5, so that they run at the top level, as the functions need. |

## 5. Names, arrays, functions, loops

| # | Point | Report | Choice |
|---|---|---|---|
| 35 | Symbol table | pp. 17–19: hash 8 × (ASCII mod 32), linear search, 32 tries | 256 bytes, 32 entries of 8 bytes at displacements that are multiples of 8. The hash takes the letter: the first character, or for FN the letter after it. The "defined" flag is bit 3. |
| 36 | Values | p. 2, p. 18 | A scalar's value is the 4-byte stored form, in the first four bytes of the 5-byte field. |
| 37 | Array storage | not described | The top of the user area, growing down toward the text (p. 5 gives the user area to user data). RUN frees it. DIM, when executed, takes (u1+1)(u2+1)(u3+1) four-byte elements, zeroed, the last subscript varying fastest; the entry's two "X" bytes (p. 19) hold the storage address. A second DIM of the same array is error 24; an array used before its DIM, error 25 (p. 12). |
| 38 | DIM bounds | p. 23: a number 0–255; appendix C: a formula | A formula, evaluated when DIM runs, truncated to an integer, 0–255 (else error 26). |
| 39 | Subscripts | p. 19 | Truncated to integers, 0 to the bound (else error 26). |
| 40 | User functions | p. 11: a 3-byte function stack, 5 deep; p. 19: an address and the parameter's displacement | The entry holds the formula's address (high byte first) and the parameter's displacement. The function stack keeps, besides the function and the return address, the parameter's old value, so that nested functions with the same parameter name do not disturb each other: 8 bytes an entry. DEF, when executed, only parses its formula. |
| 41 | FOR nesting | p. 11: "the FOR-loop stack is 4 deep"; p. 2: "nested up to 5 levels" | 4, as on p. 11, the description of the implementation. It is the build constant `FORMAX` in `src/00-head.asm`. |
| 42 | A FOR whose first value is already past the limit | Not stated: the report describes the FOR-loop stack and the parse-time nesting check (pp. 11–12) but not when the limit is tested | The loop is passed by: the run continues after the NEXT that closes it, found by counting the FORs and NEXTs that begin the lines in between (FOR and NEXT nest, p. 12). |
| 43 | NEXT | p. 12 | While typing, NEXT must close the innermost FOR (error 29). When run, it finds its variable's loop on the stack and drops the loops inside it (left by a GOTO). A FOR entered again drops its old entry. |
| 44 | GOSUB | p. 11: the address stack serves GOTO and GOSUB | Return addresses go on the address stack, 16 entries, shared with array addresses inside a statement: error 32 when it is full, 33 for a RETURN without GOSUB. |
| 45 | GOTO targets | p. 6: SORT-SCREEN-BY-SEQUENCE-NUMBERS was not implemented | Lines run in screen order; a GOTO searches the lines from the top for the sequence number (error 31 if none). |

## 6. Statements and I/O

| # | Point | Report | Choice |
|---|---|---|---|
| 46 | PRINT | p. 9, p. 23 (items separated by commas) | Items are written one after the other; a comma moves to the next column that is a multiple of 16, or to a new line from column 48. The statement ends its line. Numbers have no added blanks. |
| 47 | INPUT | p. 9: "INPUT X(2,5) > @" | The prompt as printed, with the subscripts' values. The left arrow takes back the last character typed. Only blanks may follow the number; anything else is erased and the number asked again. |
| 48 | STOP and END | p. 2 | Both end the run normally. |
| 49 | REM | p. 23 | The rest of the line is passed by. |
| 50 | Run-time errors | p. 3: "error branching" | 18 number too large, 19 division by zero, 20 number out of integer range, 21 not a number, 22 symbol table full (p. 18), 23 memory full, 24 array dimensioned twice, 25 array not dimensioned, 26 subscript out of range, 27 function not defined, 28 formula too complex (a stack full), 29 FOR and NEXT do not match, 30 FOR nested too deep, 31 no such line, 32 GOSUB nested too deep, 33 RETURN without GOSUB, 34 functions nested too deep, 35 function defined twice, 36 argument out of range (the package's function branches), 37 number too small (the package's underflow branch). |

## 7. Floating point

| # | Point | Report | Choice |
|---|---|---|---|
| 51 | The package | p. 20: Datapoint's package was bought | The original package, linked and unchanged except for the two parity conditionals of the port (FP-INTERFACE.md). |
| 52 | Comparison | p. 3 lists compare | The package has none; FCMPS is the replica's own, exact on the values. |
| 53 | Errors | p. 3: "error branching" | The package's branches are wired to the error numbers 18, 19, 21, 36 and 37 (FP-INTERFACE.md §4). |
| 54 | The power operator ↑ | p. 2 | As BASCAL computes it with the package: EXP(b · LOG a). A negative a takes LOG's domain branch (error 36). |
| 55 | PRINT's numbers | p. 9 | The package's text: six digits, one space after. |
| 56 | The output defect | — | 17DE–1801, past the package's tables, hold no code of 8008 Basic but the bytes a real Datapoint 2200 holds there after loading BASCAL (the end of the tape's boot block, then two blanks), so that the defect prints the same digits as on the 2200 for every value whose output does not depend on BASCAL's run-time state (FP-INTERFACE.md §4). They are not part of the package. |
| 57 | Speed of number conversion | — | A number of up to four digits without a point is converted with the package's FLOAT, which gives the same bytes as its ASCII conversion (checked for 0–32767) in a fraction of the time; every statement's sequence number is such a number. |
| 58 | Size | — | To fit the package and the 2 K user area in 16 K: RST 1–7 serve as one-byte calls of the commonest routines (the restart entries are free: no interrupt level is used), the rest of each 8-byte restart entry holds a small routine, and code fills the package's unused ranges. |
