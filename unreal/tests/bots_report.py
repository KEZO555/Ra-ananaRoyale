import re,sys,math,collections
d=collections.defaultdict(list)
for l in open(sys.argv[1],encoding='utf8',errors='replace'):
    m=re.search(r'@@ B (\S+) (\S+) (\S+) (\S+) (\S+)',l)
    if m: d[m[2]].append((float(m[1]),)+tuple(map(float,m.groups()[2:])))
for k,v in sorted(d.items()):
    path=sum(math.dist(a[1:3],b[1:3]) for a,b in zip(v,v[1:])); still=run=0
    for a,b in zip(v,v[1:]):
        run=run+b[0]-a[0] if math.dist(a[1:3],b[1:3])<.5 else 0; still=max(still,run)
    print(k,'samples',len(v),'path %.0f m'%path,'longest still %.0f s'%still,'z %.1f..%.1f'%(min(x[3] for x in v),max(x[3] for x in v)),'end %.0f,%.0f'%v[-1][1:3])
