"""A small wish for a finished network: every weight of the 48K's published file 3 per cent larger. What is left of it after rounding, each weight to its
nearest whole number, or with the error of each rounding carried on to the next square of the same man and sum? Judged by the sums on 1,002 positions."""
import sys, chess, copy, math
sys.path.insert(0,'tools'); from xaver48 import *
net=Net(sys.argv[1]); F=[l.strip() for l in open('data/thousand.fen')]; G=1.03
near=copy.copy(net); near.w=[math.floor(x*G+.5) for x in net.w]
carry=copy.copy(net); carry.w=net.w[:]
for man in range(12):
    for k in range(16):
        e=0.
        for q in range(64):
            i=(64*man+q)*16+k; want=net.w[i]*G+e; r=math.floor(want+.5); carry.w[i]=r; e=want-r
moved=sum(a!=b for a,b in zip(net.w,near.w)); print('weights',len(net.w),'moved by nearest',moved,'by carrying',sum(a!=b for a,b in zip(net.w,carry.w)),'largest that stays',max(abs(x) for x,y in zip(net.w,near.w) if x==y), 'weights of size 16 or less',sum(abs(x)<=16 for x in net.w))
def men(n,b): return [s-(x-128) for v in(True,False) for s,x in zip(n.sums(b,v),n.start)]
for name,m in(('nearest',near),('carried',carry)):
    num=den=err=n=0
    for f in F:
        b=chess.Board(f); a,c=men(net,b),men(m,b)
        for x,y in zip(a,c): w=.03*x; num+=w*(y-x); den+=w*w; err+=(y-x-w)**2; n+=1
    print(name,'part of the wish that arrived %.0f %%'%(100*num/den),'rms distance from the wish %.2f, size of the wish %.2f'%(math.sqrt(err/n),math.sqrt(den/n)))
