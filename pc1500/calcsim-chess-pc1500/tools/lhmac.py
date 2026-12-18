# lhmac.py SRC OUT [NAME=VALUE ...]: a small macro and conditional pass in front of the LH5801 assembler
# (tools/asm.ts, which knows labels, constants, + and -, <expr and >expr, and nothing else).
#
#   .macro NAME a,b        a macro; in its body \a and \b are the arguments, \@ a number unique to each expansion
#   ...                    (for local labels: _r\@: becomes _r17:)
#   .endm
#   NAME x,y               an expansion (macros may expand macros)
#   .if EXPR / .else / .endif   assembly-time choice; EXPR is Python over the NAME=VALUE definitions
#   {EXPR}                 replaced by the value of a Python expression over the definitions (tables, masks)
#
# The definitions are also written as constants at the top of the output, so the source can use them.
import re, sys

src, out, *defs = sys.argv[1:]
env = {}
for d in defs:
    k, v = d.split('=', 1)
    env[k] = int(v, 0)

macros, counter = {}, [0]


def subst_expr(line):
    return re.sub(r'\{([^}]+)\}', lambda m: str(eval(m.group(1), {}, dict(env))), line)


def expand(lines, depth=0):
    if depth > 20:
        raise SystemExit('lhmac: macros nested too deep')
    res, i, cond = [], 0, []
    while i < len(lines):
        raw = lines[i]
        code = raw.split(';')[0].strip()
        word = code.split()[0].lower() if code else ''
        if word == '.if':
            cond.append(bool(eval(code[3:], {}, dict(env))) and all(cond))
            i += 1
            continue
        if word == '.else':
            outer = all(cond[:-1])
            cond[-1] = outer and not cond[-1]
            i += 1
            continue
        if word == '.endif':
            cond.pop()
            i += 1
            continue
        if not all(cond):
            i += 1
            continue
        if word == '.macro':
            parts = code.split(None, 2)
            name = parts[1].upper()
            params = [p.strip() for p in parts[2].split(',')] if len(parts) > 2 else []
            body = []
            i += 1
            while lines[i].split(';')[0].strip().lower() != '.endm':
                body.append(lines[i])
                i += 1
            macros[name] = (params, body)
            i += 1
            continue
        m = re.match(r'^(\s*(?:[A-Za-z_.][\w.]*:)?\s*)([A-Za-z_][\w]*)\s*(.*)$', code)
        if m and m.group(2).upper() in macros:
            label, name, args = m.group(1).strip(), m.group(2).upper(), m.group(3)
            params, body = macros[name]
            vals = [a.strip() for a in args.split(',')] if args.strip() else []
            counter[0] += 1
            n = counter[0]
            if label:
                res.append(label)
            text = []
            for b in body:
                for p, v in sorted(zip(params, vals), key=lambda t: -len(t[0])):
                    b = b.replace('\\' + p, v)
                text.append(b.replace('\\@', str(n)))
            res += expand(text, depth + 1)
            i += 1
            continue
        res.append(subst_expr(raw))
        i += 1
    return res


lines = open(src).read().split('\n')
body = expand(lines)
head = [f'{k} = {v}' for k, v in env.items()]
open(out, 'w').write('\n'.join(head + body) + '\n')
