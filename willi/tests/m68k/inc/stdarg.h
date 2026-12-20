/* stdarg.h for Willi's freestanding 68k test build: the compiler's own variable arguments. */
#ifndef WILLI_M68K_STDARG_H
#define WILLI_M68K_STDARG_H
typedef __builtin_va_list va_list;
#define va_start(v, l) __builtin_va_start(v, l)
#define va_end(v) __builtin_va_end(v)
#define va_arg(v, t) __builtin_va_arg(v, t)
#endif
