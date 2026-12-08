#!/usr/bin/env python3
"""Messiah.app: the vowel of every sung note of "For unto us a child is born" (project decision, 26 Nov 2026:
"a formant per voice part chosen by vowel, following the text's vowels where possible").

The part files of Nicolas Sceaux's edition (CC BY-SA 4.0; read from MESSIAH_SRC, default
the repository's shared/messiah-score/src-nsceaux/AMchorus) carry no lyrics, but they mark
the melismas (\\melisma ... \\melismaEnd and beamed groups); so every note that starts a syllable is
known. Jennens's text (public domain) is aligned to each part's syllables phrase by phrase (rests split
the phrases) with a small dynamic programme: each phrase is a chain of text pieces (a whole sentence
part, or its tail, or any span of it, in rising cost), cheaper when it continues where the last piece
stopped, and the acclamations' accented syllables (the events' accents: Won-, Coun-, God, ev-, Prince)
must fall on the stressed ones. The note's vowel is its syllable's sung vowel class
(a e i o u @ = open, front, close, rounded, close rounded, neutral).
    python3 lyrics_fuu.py [part]       prints the alignment (bar.16th syllable) for checking
Our reader of the part files follows dsp-shared lily.py (c64/demos/demo-score) token for token, so the
note starts are the events' starts."""
import json, os, re, sys

REPO = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..')
SRC = os.environ.get('MESSIAH_SRC', os.path.join(REPO, 'shared', 'messiah-score', 'src-nsceaux', 'AMchorus'))
EVENTS = os.environ.get('MESSIAH_FUU_EVENTS', os.path.join('build', 'for_unto_us.events.json'))
NAMES = {'do': 0, 're': 2, 'mi': 4, 'fa': 5, 'sol': 7, 'la': 9, 'si': 11}
TOK = re.compile(
    r"(?P<mr>R1(?:\*(?P<mrn>\d+))?)"
    r"|(?P<rest>r(?![a-z]))(?P<rd>\d+\.?)?"
    r"|(?P<n>do|re|mi|fa|sol|la|si)(?P<acc>dd|bb|d|b)?(?P<oct>[',]*)!?(?P<d>\d+\.?)?"
    r"|(?P<tie>~)"
    r"|(?P<mel>\\melisma(?!End))|(?P<melend>\\melismaEnd)"
    r"|(?P<bo>\[)|(?P<bc>\])")

def dur16(d):
    n = 16 // int(d.rstrip('.'))
    return n * 3 // 2 if d.endswith('.') else n

def parse(path):
    """[(start16, syllable_start)] for every note (ties merged), as lily.py counts time."""
    text = open(path).read()
    text = re.sub(r'%.*', '', text)
    text = re.sub(r'\\(?!melisma)[a-zA-Z]+', ' ', text)
    text = re.sub(r'"[^"]*"', ' ', text)
    out, t, dur, tie, mel, beam, beam_first = [], 0, '4', False, False, False, False
    for m in TOK.finditer(text):
        if m.group('mr'):
            t += 16 * int(m.group('mrn') or 1)
        elif m.group('rest'):
            if m.group('rd'):
                dur = m.group('rd')
            t += dur16(dur); tie = False
        elif m.group('n'):
            if m.group('d'):
                dur = m.group('d')
            n16 = dur16(dur)
            if tie and out and out[-1][0] + out[-1][2] == t:
                s, syl, d = out[-1]
                out[-1] = (s, syl, d + n16)
            else:
                syl = not mel and not (beam and not beam_first)
                out.append((t, syl, n16))
                beam_first = False
            tie = False
            t += n16
        elif m.group('tie'):
            tie = True
        elif m.group('mel'):
            mel = True
        elif m.group('melend'):
            mel = False
        elif m.group('bo'):
            beam, beam_first = True, False     # the note before '[' starts the group (Sceaux writes 'do'' [ si' ]')
        elif m.group('bc'):
            beam = False
    return out

# Jennens's text, the sung vowel classes; '*' marks the stressed syllables of the acclamations
TEXT = [
    [('For', 'o'), ('un', '@'), ('to', 'u'), ('us', '@'), ('a', '@'), ('child', 'a'), ('is', 'i'), ('born', 'o')],
    [('un', '@'), ('to', 'u'), ('us', '@'), ('a', '@'), ('son', '@'), ('is', 'i'), ('gi', 'i'), ('ven', 'e')],
    [('and', 'a'), ('the', '@'), ('go', '@'), ('vern', 'e'), ('ment', 'e'), ('shall', 'a'), ('be', 'i'),
     ('up', '@'), ('on', 'o'), ('his', 'i'), ('shoul', 'o'), ('der', '@')],
    [('and', 'a'), ('his', 'i'), ('name', 'e'), ('shall', 'a'), ('be', 'i'), ('call', 'o'), ('ed', 'e')],
    [('*Won', '@'), ('der', 'e'), ('ful', 'u')],
    [('*Coun', 'a'), ('sel', 'e'), ('lor', 'o')],
    [('the', '@'), ('migh', 'a'), ('ty', 'i'), ('*God', 'o')],
    [('the', '@'), ('*ev', 'e'), ('er', '@'), ('last', 'a'), ('ing', 'i'), ('Fa', 'a'), ('ther', '@')],
    [('the', '@'), ('*Prince', 'i'), ('of', 'o'), ('Peace', 'i')],
]

def align(notes, accents):
    """notes: [(start, syl, dur)] -> {start: (word, vowel)} for every note (melisma notes take their
    syllable's vowel)."""
    syls = []                                   # [start, end, n_notes]
    for s, syl, d in notes:
        if syl or not syls:
            syls.append([s, s + d, 1])
        else:
            syls[-1][1] = s + d; syls[-1][2] += 1
    chunks, cur = [], []
    for x in syls:
        if cur and x[0] > cur[-1][1]:
            chunks.append(cur); cur = []
        cur.append(x)
    if cur:
        chunks.append(cur)
    result, prev = {}, (len(TEXT) - 1, len(TEXT[-1]))       # (unit, position after the last piece)
    INF = 1e9
    for ch in chunks:
        n = len(ch)
        # dp[k] = {(unit, end): (cost, back)}
        dp = [dict() for _ in range(n + 1)]
        dp[0][prev] = (0.0, None)
        for k in range(n):
            for (pu, pe), (c0, _) in list(dp[k].items()):
                for u, unit in enumerate(TEXT):
                    for i in range(len(unit)):
                        for j in range(i + 1, len(unit) + 1):
                            m = j - i
                            if k + m > n:
                                break
                            cost = 0.0 if (i == 0 and j == len(unit)) else (1.0 if j == len(unit) else 2.2)
                            cont = (u == pu and i == pe) or (pe == len(TEXT[pu]) and u == (pu + 1) % len(TEXT) and i == 0)
                            cost += 0.0 if cont else 0.6
                            for q in range(m):
                                word = unit[i + q][0]
                                st = ch[k + q][0]
                                if (st in accents) != word.startswith('*'):
                                    cost += 3.0
                                if ch[k + q][2] >= 4 and word not in ('born', 'gi'):
                                    cost += 1.2
                            tot = c0 + cost
                            key = (u, j)
                            if tot < dp[k + m].get(key, (INF,))[0]:
                                dp[k + m][key] = (tot, (k, pu, pe, u, i, j))
        if not dp[n]:
            continue
        key = min(dp[n], key=lambda kk: dp[n][kk][0])
        prev = key
        k, kk = n, key
        while k > 0:
            c, back = dp[k][kk]
            k0, pu, pe, u, i, j = back
            for q in range(j - i):
                result[ch[k0 + q][0]] = (TEXT[u][i + q][0].lstrip('*'), TEXT[u][i + q][1], ch[k0 + q][1])
            k, kk = k0, (pu, pe)
    out = {}
    for s, syl, d in notes:                     # every note: its syllable's vowel
        pass
    for st, (w, vw, end) in result.items():
        out[st] = (w, vw, end)
    return out

CHORALE_EVENTS = os.environ.get('MESSIAH_CHORALE_EVENTS', os.path.join('build', 'chorale.events.json'))
# BWV 245/40, "Ach Herr, lass dein lieb Engelein" (Martin Schalling's text, public domain): the Stollen
# (sung twice, lines 1-3 then 4-6) and the Abgesang; sung vowel classes as above
STOLLEN = ['Ach a', 'Herr e', 'lass a', 'dein a', 'lieb i', 'En e', 'ge @', 'lein a',
           'am a', 'letz e', 'ten @', 'End e', 'die i', 'See e', 'le @', 'mein a',
           'in i', 'A a', 'bra a', 'hams a', 'Schoss o', 'tra a', 'gen @']
STOLLEN2 = ['den e', 'Leib a', 'in i', 'seim a', 'Schlaf a', 'kaem e', 'mer @', 'lein a',
            'gar a', 'sanft a', 'ohn o', 'ein a', 'ge @', 'Qual a', 'und u', 'Pein a',
            'ruhn u', 'bis i', 'am a', 'jueng i', 'sten @', 'Ta a', 'ge @']
ABGESANG = ['Als a', 'dann a', 'vom o', 'Tod o', 'er e', 'we e', 'cke @', 'mich i',
            'dass a', 'mei a', 'ne @', 'Au a', 'gen @', 'se e', 'hen @', 'dich i',
            'in i', 'al a', 'ler @', 'Freud o', 'o o', 'Got o', 'tes @', 'Sohn o',
            'mein a', 'Hei a', 'land a', 'und u', 'Ge @', 'na a', 'den @', 'thron o',
            'Herr e', 'Je e', 'su u', 'Christ i', 'er e', 'hoe e', 're @', 'mich i', 'er e', 'hoe e', 're @', 'mich i',
            'ich i', 'will i', 'dich i', 'prei a', 'sen @', 'e e', 'wig i', 'lich i']

def chorale_vowels():
    """The chorale is homophonic: a syllable on each soprano note that starts on a beat (Bach's
    off-beat quavers are passing notes on the same syllable); the text runs along the soprano's
    syllables (the Stollen 23 + 2 bars of transition each, the Abgesang 52), and every part takes the
    vowel sounding in the soprano at its note's start."""
    ev = json.load(open(CHORALE_EVENTS)); B = ev['beat']
    syl = [n for n in ev['lines']['S'] if n[0] % B == 0]
    text = STOLLEN + ['- @', '- @'] + STOLLEN2 + ['- @', '- @'] + ABGESANG
    starts = [n[0] for n in syl]
    vw = [text[min(i, len(text) - 1)].split()[1] for i in range(len(syl))]
    res = {}
    for part, notes in ev['lines'].items():
        table, j = {}, 0
        for st, du, mi, fl in notes:
            while j + 1 < len(starts) and starts[j + 1] <= st:
                j += 1
            table[st] = vw[j]
        res[(os.path.basename(CHORALE_EVENTS), part)] = table
    return res, len(syl), len(text)

def vowels():
    """{('for_unto_us.events.json', part): {start16: vowel}} for the four choir parts (and the chorale's)."""
    acc = set(json.load(open(EVENTS)).get('accents', []))
    res = {}
    for part in ('vcanto', 'valto', 'vtenore', 'vbasso'):
        notes = parse(os.path.join(SRC, part + '.ily'))
        al = align(notes, acc)
        table = {}
        sy = sorted(al.items())
        j = 0
        for s, syl, d in notes:
            while j + 1 < len(sy) and sy[j + 1][0] <= s:
                j += 1
            if sy and sy[j][0] <= s < sy[j][1][2]:
                table[s] = sy[j][1][1]
        res[('for_unto_us.events.json', part)] = table
    try:
        res.update(chorale_vowels()[0])
    except OSError:
        pass
    try:
        res.update(more_vowels()[0])
    except OSError:
        pass
    return res

if __name__ == '__main__':
    acc = set(json.load(open(EVENTS)).get('accents', []))
    ev = json.load(open(EVENTS))['lines']
    for part in sys.argv[1:] or ('vcanto', 'valto', 'vtenore', 'vbasso'):
        notes = parse(os.path.join(SRC, part + '.ily'))
        evs = [n[0] for n in ev[part]]
        mine = [n[0] for n in notes]
        print('%s: %d notes (events %d), starts %s' % (part, len(mine), len(evs), 'match' if mine == evs else 'DIFFER'))
        al = align(notes, acc)
        line = []
        for st in sorted(al):
            w, vw, end = al[st]
            line.append('%d.%d %s' % (st // 16 + 1, st % 16, w))
        print('  ' + ' | '.join(line))


# ---- Glory to God and Rejoice greatly: the edition carries lyrics files (Sceaux's lyrics*.ily); every
# syllable goes to the next note that starts one (not inside a slur, a tie or \melisma)
SUITE = os.environ.get('MESSIAH_SUITE_SRC', os.path.join(REPO, 'shared', 'messiah-score', 'src-nsceaux'))
WORDV = {'glo': 'o', 'ry': 'i', 'to': 'u', 'god': 'o', 'in': 'i', 'the': '@', 'high': 'a', 'est': 'e', 'and': 'a',
         'peace': 'i', 'on': 'o', 'earth': '@', 'good': 'u', 'will': 'i', 'wards': 'o', 'men': 'e',
         're': 'i', 'joice': 'o', 'great': 'e', 'ly': 'i', 'o': 'o', 'daugh': 'o', 'ter': '@', 'of': 'o', 'si': 'a',
         'shout': 'a', 'je': 'e', 'ru': 'u', 'sa': 'a', 'lem': 'e', 'be': 'i', 'hold': 'o', 'thy': 'a',
         'king': 'i', 'cometh': '@', 'un': '@', 'thee': 'i', 'he': 'i', 'is': 'i', 'righ': 'a', 'teous': '@',
         'viour': '@', 'shall': 'a', 'speak': 'i', 'hea': 'i', 'then': '@'}
TOK2 = re.compile(
    r"(?P<mr>R1(?:\*(?P<mrn>\d+))?)"
    r"|(?P<rest>r(?![a-z]))(?P<rd>\d+\.?)?"
    r"|(?P<n>do|re|mi|fa|sol|la|si)(?P<acc>dd|bb|d|b)?(?P<oct>[',]*)!?(?P<d>\d+\.?)?"
    r"|(?P<tie>~)|(?P<mel>\\melisma(?!End))|(?P<melend>\\melismaEnd)|(?P<so>\()|(?P<sc>\))")

def parse_slurs(path):
    text = open(path).read()
    text = re.sub(r'%.*', '', text)
    text = re.sub(r'\\(?!melisma)[a-zA-Z]+', ' ', text)
    text = re.sub(r'"[^"]*"', ' ', text)
    out, t, dur, tie, mel, slur = [], 0, '4', False, False, 0
    for m in TOK2.finditer(text):
        if m.group('mr'):
            t += 16 * int(m.group('mrn') or 1)
        elif m.group('rest'):
            if m.group('rd'):
                dur = m.group('rd')
            t += dur16(dur); tie = False
        elif m.group('n'):
            if m.group('d'):
                dur = m.group('d')
            n16 = dur16(dur)
            if tie and out and out[-1][0] + out[-1][2] == t:
                out[-1] = (out[-1][0], out[-1][1], out[-1][2] + n16)
            else:
                out.append((t, not mel and slur < 2, n16))
                if slur == 1:
                    slur = 2
            tie = False
            t += n16
        elif m.group('tie'):
            tie = True
        elif m.group('mel'):
            mel = True
        elif m.group('melend'):
            mel = False
        elif m.group('so'):
            slur = 1 if out else 0          # the slur starts at the last note: the following ones continue it
            if out:
                slur = 2
        elif m.group('sc'):
            slur = 0
    return out

def lyric_tokens(path):
    text = open(path).read()
    text = re.sub(r'%.*', '', text)
    toks = [w for w in re.split(r'\s+', text) if w and w not in ('--', '__', '_')]
    return [re.sub(r'[^A-Za-z]', '', w).lower() for w in toks if re.sub(r'[^A-Za-z]', '', w)]

def suite_vowels(piece, folder, parts, events_name):
    ev = json.load(open(os.path.join(os.path.dirname(EVENTS), events_name)))
    res, report = {}, []
    for part, lyr in parts:
        notes = parse_slurs(os.path.join(SUITE, folder, part + '.ily'))
        toks = lyric_tokens(os.path.join(SUITE, folder, lyr + '.ily'))
        syl = [n for n in notes if n[1]]
        evs = [n[0] for n in ev['lines'][part]]
        report.append('%s %s: %d notes (events %d, %s), %d syllables, %d lyric tokens' % (
            piece, part, len(notes), len(evs), 'match' if [n[0] for n in notes] == evs[:len(notes)] else 'DIFFER',
            len(syl), len(toks)))
        starts = [n[0] for n in syl]
        vw = [WORDV.get(toks[i], 'a') if i < len(toks) else 'a' for i in range(len(syl))]
        table, j = {}, 0
        for st, du, mi, fl in ev['lines'][part]:
            if not starts:
                break
            # the da capo (Rejoice): times beyond the parsed part map back by the part's length
            s0 = st % (notes[-1][0] + notes[-1][2]) if notes else st
            while j + 1 < len(starts) and starts[j + 1] <= s0:
                j += 1
            if j > 0 and starts[j] > s0:
                j = 0
                while j + 1 < len(starts) and starts[j + 1] <= s0:
                    j += 1
            table[st] = vw[j]
        res[(events_name, part)] = table
    return res, report

def more_vowels():
    res, rep = {}, []
    for args in (('glory', 'ASchorus', [('vcanto', 'lyrics1'), ('valto', 'lyrics2'), ('vtenore', 'lyrics3'), ('vbasso', 'lyrics4')], 'glory.events.json'),
                 ):     # (Rejoice: its 12/8 part file needs the 32nd-based reader; the soloist keeps one vowel)
        r, p = suite_vowels(*args)
        res.update(r); rep += p
    return res, rep
