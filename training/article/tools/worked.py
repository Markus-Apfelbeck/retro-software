import sys, chess, json
sys.path.insert(0,'tools'); from xaver48 import *
net=Net(sys.argv[1]); b=chess.Board("8/p5p1/r5k1/7R/8/8/6PP/6K1 w - - 1 35"); c=b.copy(); c.push_san("Rc5")
print('prod',net.prod); print('sign',net.sign); print('start',[x-128 for x in net.start])
for name,x in(('before',b),('after',c)):
    for view in(True,False):
        t=net.turned(x,view); s=net.sums(x,view); print(name,'White' if view else 'Black','turned',t)
        for sq,p in sorted(x.piece_map().items()): print('  ',p.symbol(),chess.square_name(sq),net.row(p,sq,view,t))
        print('   sums',s); print('   terms',[g*net.prod[min(max(v,0),48)] for v,g in zip(s,net.sign)],net.view(s))
    print(net.value(x),centipawns(net.value(x)))
