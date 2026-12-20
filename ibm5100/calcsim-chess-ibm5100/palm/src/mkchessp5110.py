"""mkchessp5110.py EMPTY.imd IMAGE OUT.imd: the diskette of CalcSim Chess IBM 5100 PALM for the IBM 5110 (5114 drive 1).
EMPTY is the project's labelled empty 5114 diskette (no IBM file content). The diskette is started the way IBM
starts its diagnostic diskette: DCP diagnostic mode, call function 0, which reads FILE 1 into storage from X'0800'
(up to the label's end of data) and runs it from X'0800' (IBM 5110 MIM SY31-0550-2, pp. 4-12 to 4-17 and 4-26).
Measured on the project's 5110 model with IBM's ROS, the read test accepts a diskette when
  - the volume label's volume ID is DIAG01 (another ID: ERROR 020), and
  - cylinder 0, side 1, record 1 holds a file label (a deleted slot: ERROR 021).
File 1 (CHESSP, cylinder 2): at X'0800' LDHI R0,R0,+2 / X'1000' (a jump), zeros, and from X'1000' the program image.
File 2 (README, its label in cylinder 0, side 1, record 1): one sector of text, what the diskette is."""
import sys, codecs


# ImageDisk (IMD) read and write
SZ=[128,256,512,1024,2048,4096,8192]
def read(path):
    ref=open(path,'rb').read(); i=ref.index(b'\x1a')+1; tracks=[]
    while i<len(ref):
        mode,cyl,head,ns,sz=ref[i:i+5]; i+=5
        smap=list(ref[i:i+ns]); i+=ns
        cmap=hmap=None
        if head&0x80: cmap=list(ref[i:i+ns]); i+=ns
        if head&0x40: hmap=list(ref[i:i+ns]); i+=ns
        secs=[]
        for _ in range(ns):
            t=ref[i]; i+=1
            if t==0: secs.append((t,None))
            elif t%2==0: secs.append((t,bytes([ref[i]])*SZ[sz])); i+=1
            else: secs.append((t,ref[i:i+SZ[sz]])); i+=SZ[sz]
        tracks.append(dict(mode=mode,cyl=cyl,head=head,sz=sz,smap=smap,cmap=cmap,hmap=hmap,secs=secs))
    return ref[:ref.index(b'\x1a')],tracks
def write(path,comment,tracks):
    out=bytearray(comment+b'\x1a')
    for t in tracks:
        ns=len(t['smap']); out+=bytes([t['mode'],t['cyl'],t['head'],ns,t['sz']])+bytes(t['smap'])
        if t['cmap']: out+=bytes(t['cmap'])
        if t['hmap']: out+=bytes(t['hmap'])
        for typ,data in t['secs']:
            if data is None: out+=b'\x00'
            elif len(set(data))==1: out+=bytes([2 if typ in (1,2) else 4 if typ in(3,4) else typ+1 - (typ%2==0), data[0]])
            else: out+=bytes([1 if typ in(1,2) else 3 if typ in (3,4) else typ - (typ%2==0)])+data
    open(path,'wb').write(out)


imdlib = type('imdlib', (), {'read': staticmethod(read), 'write': staticmethod(write)})
e = lambda s: codecs.encode(s, 'cp500')
empty, image, out = sys.argv[1:4]
img = open(image, 'rb').read()
body = bytes.fromhex('d0011000') + bytes(0x800 - 4) + img
body += bytes(-len(body) % 512)
n = len(body) // 512
c, t = imdlib.read(empty)
def track(cyl, head):
    return [x for x in t if x['cyl'] == cyl and x['head'] == head][0]
def put(cyl, head, r, data, typ=1):
    tr = track(cyl, head)
    tr['secs'][tr['smap'].index(r)] = (typ, data)
def addr(k):                         # the k-th 512-byte sector from cylinder 2 (15 a side) as CCHRR
    return '%02d%d%02d' % (2 + k // 30, (k % 30) // 15, k % 15 + 1)
def hdr1(name, first, last, eod):
    h = bytearray(e(' ') * 128)
    h[0:4] = e('HDR1'); h[5:5 + len(name)] = e(name)
    h[22:27] = e('  128'); h[28:33] = e(first); h[33] = e('2')[0]; h[34:39] = e(last); h[43] = e('E')[0]
    h[74:79] = e(eod)
    return bytes(h)
assert n <= 22, n
# the volume label: volume ID DIAG01 (the owner stays)
tr = track(0, 0); i = tr['smap'].index(7); v = bytearray(tr['secs'][i][1]); v[4:10] = e('DIAG01'); tr['secs'][i] = (1, bytes(v))
put(0, 0, 8, hdr1('CHESSP', addr(0), addr(21), addr(n)))
put(0, 1, 1, hdr1('README', addr(22), addr(22), addr(23)) + e(' ') * 128)
text = ('CHESS 5110 PALM. START: HOLD CMD AND PRESS HOLD, HOLD CMD AND PRESS NUMERIC -, HOLD CMD AND PRESS '
        'NUMERIC X, C 0 EXECUTE, THEN FOLLOW THE DISKETTE READ TEST: REMOVE, C, INSERT THIS DISKETTE, C. '
        'MOVES: E2E4 OR 5254 + EXECUTE. 0 = GO, 1-5 = LEVEL, N = NEW. RESTART ENDS IT. CALCSIM 2026.')
note = e(text.ljust(512))[:512]
chunks = [body[j:j + 512] for j in range(0, len(body), 512)] + [None] * (22 - n) + [note]
for k, ch in enumerate(chunks):
    if ch is None:
        continue
    a = addr(k); cyl, head, r = int(a[:2]), int(a[2]), int(a[3:])
    assert track(cyl, head)['sz'] == 2
    put(cyl, head, r, ch)
imdlib.write(out, b'IMD 1.18: 11/12/2026  0:00:00\r\nIBM 5114 diskette 2D, CHESS 5110 PALM (CalcSim, 2026)\r\n', t)
print(n, 'sectors;', out)
