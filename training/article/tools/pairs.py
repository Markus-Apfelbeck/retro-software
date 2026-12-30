"""Pairs of match 1340 (public record): each opening twice, colours exchanged. Prints the five outcomes, the score, the spread of a pair and the margin."""
import re, math, collections, sys
g=[]; h={}
for l in open(sys.argv[1] if len(sys.argv)>1 else 'data/match1340.pgn'):
    m=re.match(r'\[(\w+) "(.*)"\]',l)
    if m: h[m[1]]=m[2]
    elif l.strip()=='' and 'Result' in h: g.append(h); h={}
pt={'1-0':1,'0-1':0,'1/2-1/2':.5}; s=[]
for x in g: r=pt[x['Result']]; s.append(r if x['White'].startswith('CalcSim') else 1-r)
assert all(g[i]['Opening']==g[i+1]['Opening'] and g[i]['White']!=g[i+1]['White'] for i in range(0,len(g),2))
p=[s[i]+s[i+1] for i in range(0,len(s),2)]; c=collections.Counter(p); n=len(p); m=sum(p)/n; v=sum((x-m)**2 for x in p)/(n-1)
se=math.sqrt(v/n)/2; q=m/2; elo=lambda q:-400*math.log10(1/q-1)
print('games',len(g),'wins',s.count(1),'draws',s.count(.5),'losses',s.count(0)); print('pairs',n,{k:c[k] for k in(0,.5,1,1.5,2)},'mean',m,'variance',v,'sd of a pair',math.sqrt(v))
gv=sum((x-q)**2 for x in s)/(len(s)-1); print('score %.4f se %.5f 95%% %.4f..%.4f elo %.1f [%.1f, %.1f]'%(q,se,q-1.96*se,q+1.96*se,elo(q),elo(q-1.96*se),elo(q+1.96*se)),'counted as single games se %.5f'%math.sqrt(gv/len(s)))
