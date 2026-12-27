"""OpenStreetMap extract -> compact game map (metres, x=east, z=south)."""
import json, math, os, collections
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')
S,W,N,E=32.1770,34.8640,32.1885,34.8790
LA,LO=(S+N)/2,(W+E)/2
KX=111320*math.cos(math.radians(LA)); KZ=110900
HX,HZ=(E-W)*KX/2,(N-S)*KZ/2
def P(g): return [[round((p['lon']-LO)*KX,2),round(-(p['lat']-LA)*KZ,2)] for p in g if p]
def area(p): return sum(p[i-1][0]*p[i][1]-p[i][0]*p[i-1][1] for i in range(len(p)))/2
def clean(p):
    if len(p)>1 and p[0]==p[-1]: p=p[:-1]
    o=[]
    for q in p:
        if not o or math.dist(o[-1],q)>.25: o.append(q)
    if len(o)>2 and math.dist(o[0],o[-1])<.25: o.pop()
    return o
inside=lambda q,m=0: abs(q[0])<HX-m and abs(q[1])<HZ-m
els=json.load(open(R+'/data/raanana-osm.json'))['elements']
WID=dict(primary=14,secondary=13,tertiary=10,residential=7,unclassified=7,living_street=6,service=4.5,pedestrian=6,footway=2.2,path=2,cycleway=2.2,track=3)
b,r,a,t,poi,adr,en=[],[],[],[],[],[],{}
LM={881915662:'hall',881915663:'syn',922227523:'water',390188621:'tank',391086886:'yad',1058163475:'yadtop'}   # landmarks with their own model
name=lambda g:g.get('name:he') or g.get('name') or g.get('brand') or ''
cat=lambda g:g.get('shop') or g.get('amenity') or g.get('office') or g.get('leisure') or ''
SKIP=('parcel_locker','parking_entrance','parking','clock','bench','money_transfer')
def lev(s):
    try: return max(1,int(float(s)))
    except: return 0
for e in els:
    g=e.get('tags',{}); ty=e['type']
    if ty=='node':
        q=P([e])[0]
        if g.get('natural')=='tree' and inside(q): t.append(q)
        elif inside(q,4):
            if 'addr:housenumber' in g: adr.append((q,g))
            if name(g) and cat(g) and cat(g) not in SKIP: poi.append(dict(x=q[0],z=q[1],n=name(g),k=cat(g)))
        continue
    if 'building' in g:
        rings=[e['geometry']] if ty=='way' else [m['geometry'] for m in e.get('members',[]) if m.get('role')=='outer' and m.get('geometry')]
        for ring in rings:
            p=clean(P(ring))
            if len(p)<3 or not all(inside(q,3) for q in p): continue
            A=area(p)
            if abs(A)<14: continue
            if A<0: p.reverse()
            b.append(dict(p=p,a=round(abs(A)),t=g['building'],l=lev(g.get('building:levels')),n=name(g),c=cat(g),h=g.get('addr:housenumber',''),st=g.get('addr:street',''),k=LM.get(e['id'],''),r=g.get('roof:shape','')))
    elif 'highway' in g and ty=='way':
        k=g['highway'].replace('_link','')
        if g.get('name:en'): en[g.get('name:he') or g.get('name')]=g['name:en']
        w=WID.get(k,0)
        if k in('primary','secondary','tertiary'):   # real lane count; each carriageway of a dual road is its own way
            one=g.get('oneway')=='yes'; ln=lev(g.get('lanes')) or (1 if one else 2)
            if k!='tertiary' and one: ln=max(2,ln)
            w=ln*3.3+(.6 if one and ln>1 else 2.6)
        if k not in WID or g.get('footway') in('sidewalk','crossing') or g.get('tunnel') or g.get('area')=='yes': continue
        p=clean(P(e['geometry']))if e['geometry'][0]!=e['geometry'][-1] else P(e['geometry'])
        # split where leaving the bounds
        cur=[]
        for q in p+[None]:
            if q and inside(q): cur.append(q)
            else:
                if len(cur)>1: r.append(dict(p=cur,k=k,w=round(w,1),n=g.get('name:he') or g.get('name') or '',o=int(g.get('oneway')=='yes'),j=int('junction' in g)))
                cur=[]
    elif ty=='way' and ('leisure' in g or g.get('landuse') in('grass','recreation_ground','forest','village_green')):
        k=g.get('leisure') or 'grass'
        if k not in('park','pitch','playground','garden','grass','dog_park','track'): continue
        p=clean(P(e['geometry']))
        if len(p)>2 and any(inside(q) for q in p):
            p=[[max(-HX,min(HX,x)),max(-HZ,min(HZ,z))] for x,z in p]
            if area(p)<0:p.reverse()
            a.append(dict(p=p,k=k,n=g.get('name:he') or g.get('name') or '',s=g.get('sport','')))
def pip(p,q):
    c=False
    for i in range(len(p)):
        (x1,z1),(x2,z2)=p[i-1],p[i]
        if (z1>q[1])!=(z2>q[1]) and q[0]<(x2-x1)*(q[1]-z1)/(z2-z1)+x1: c=not c
    return c
for q,g in adr:
    for o in b:
        if not o['h'] and pip(o['p'],q): o['h']=g['addr:housenumber']; o['st']=g.get('addr:street',''); break
for o in b:                                       # compact: leave empty fields out
    for k in('n','c','h','st','k','r'):
        if not o[k]: del o[k]
out=dict(en=en,hx=round(HX,1),hz=round(HZ,1),b=b,r=r,a=a,t=t,poi=poi)
json.dump(out,open(R+'/public/map.json','w'),ensure_ascii=False,separators=(',',':'))
print('half',HX,HZ,'buildings',len(b),'roads',len(r),'areas',len(a),'trees',len(t),'poi',len(poi))
print(collections.Counter(x['t'] for x in b).most_common(12))
print(collections.Counter(x['k'] for x in r)); print(collections.Counter(x['k'] for x in a))
s=sorted(x['a'] for x in b); print('area pct',[s[int(len(s)*q)] for q in(.05,.25,.5,.75,.95)])
print('verts',sum(len(x['p']) for x in b), os.path.getsize(R+'/public/map.json'))

print('named',sum('n' in x for x in b),'numbers',sum('h' in x for x in b),'landmarks',[x['k'] for x in b if 'k' in x])
