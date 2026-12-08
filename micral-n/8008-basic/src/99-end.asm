* 8008 Basic: a replica of the 1974 Illinois 8008 BASIC interpreter.
* Copyright (c) 2026 the 8008 Basic authors. MIT licence, see LICENSE.
*
* 99-END: the end of the code and tables.  HEAPLO is the first byte
* after them; the size test checks that it lies below the RAM pages
* (RAMLO).  The arrays live in the user area, from its top (HEAPL).
HEAPLO EQU *
       END
