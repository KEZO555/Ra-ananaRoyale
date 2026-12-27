// Second stretch of Ahuza, 108-125, west of the town hall. Volumes follow the photographs: one mapped outline often holds several
// buildings (117 = arcade, terraces, Beit Chabad and the brown 115). Photos: nadavs23 / Mapillary, CC BY-SA 4.0. Heights are estimates.
import * as THREE from 'three';
import {paint} from './kit.js';
export const FACADES2=[['a117',290,272],['a125',222,264],['a111',349,297],['a109',374,304],['kl1',413,303],['a118',290,226],['a112',355,232],['a110',395,238]];
const CELL2=['mab','dak90','shutr','madia','nona','cubes','w125a','w125b','bandwin','chwin','bess','chabad','guapas','acc','st1','st2','shutl','strip8','w8','pk1','pk2','sandl','madras','macabi','meu','fence','shib','poal','w125c','bandwin2','st3','conc'];
export function facades2({D,B,M,ph,blds,wall,face,slab,flat,win,text,solid,at,hx,put,keep,roadAt,F,W,body,shop,cap,names}){
  const pic=(k,w,s,hw,y0,y1,d=.05,c=[1,1,1])=>{const i=CELL2.indexOf(k),u=i%8/8+.002,U=u+.121,v=1-(i>>3)/4-.004,a=w.P(s-hw,y0,d);B(a[0],a[2],'pic2').quad(a,w.P(s+hw,y0,d),w.P(s+hw,y1,d),w.P(s-hw,y1,d),w.n,u,U,v-.242,v,c)};
  const Q=(w,s,d)=>{const v=w.P(s,0,d);return[v[0],v[2]]},rect=(w,s0,s1,d0,d1)=>[Q(w,s0,d1),Q(w,s1,d1),Q(w,s1,d0),Q(w,s0,d0)];
  const clear=(w,s0,s1,R=4.2)=>{for(let s=s0;s<=s1;s+=5)for(const e of[3,8,13]){const q=Q(w,s,e);keep.push([...q,R])}};
  const walls=(p,H,k,c,sc=.3)=>{body(p,H);const w=W(p);w.forEach(v=>face(k,v,0,v.l,0,H,c,sc));return w};
  const grid=(ks,w,s0,s1,step,hw,ys,hh,d,c)=>{const n=Math.max(1,Math.round((s1-s0)/step));for(let i=0;i<n;i++)ys.forEach((y,j)=>pic(ks[(i*2+j)%ks.length],w,s0+(i+.5)*(s1-s0)/n,hw,y-hh,y+hh,d,c))};
  const sign=(w,s,y,str,h,o,d=.14)=>text(w,s,y,d,str,h,o),plate=(w,s,y,n)=>sign(w,s,y,n,.42,{w:150,font:86,color:'#ffffff',bg:'#17613f'});
  const awn=(w,s,hw,c,y=2.95,dep=.8)=>{const a=w.P(s,y,dep);B(a[0],a[2],'plain').box(...a,hw,.05,dep,w.yaw,hx(c))};
  const ac=(w,s,y)=>slab('plain',w,s,y,.25,.42,.3,.2,hx('#dcdcd6'));
  const off=(w,s,d,m=.7)=>{while(d>1&&roadAt(...Q(w,s,d)).d<m)d-=.3;return d};
  // Pais lottery kiosk, blue and orange, as on both sides of the street
  const kiosk=(w,s,d0)=>{const d=off(w,s,d0,2),o='#dd6420',b='#21479c';if(d<2)return;slab('plain',w,s,.75,d,1.15,.75,1,hx(o));slab('plain',w,s,1.9,d,1,.42,.85,hx('#26303c'));for(const k of[-1,1])slab('plain',w,s+k,1.7,d,.16,.95,1,hx(o));slab('plain',w,s,2.45,d,1.95,.14,1.35,hx(b));slab('plain',w,s,2.85,d,.95,.32,.8,hx(b));slab('plain',w,s,3.65,d,1.05,.5,.35,hx('#e9ebee'));text(w,s,3.65,d+.37,'לוטו',.8,{w:300,font:100,color:'#d22f2f',bg:'#f5f6f8'});slab('plain',w,s-.4,1,d+1.01,.3,.4,.02,hx(b));const q=Q(w,s,d);ph.box(...q,2.4,2,w.yaw,0,3);keep.push([...q,4])};
  // the old ficus trees on the strip between Ahuza and the parking lane
  const ficus=(w,s0,s1)=>{for(let s=s0;s<=s1;s+=7.5){let road=0,m=.25,o=null;for(let d=1;d<17;d+=.2){const q=Q(w,s,d),e=roadAt(...q).d;if(e<-.5){if(o)break;road=1}else if(road&&e>m){m=e;o=q}}if(o){put('t0',o[0],0,o[1],s*1.7,1.55+(s*7%3)*.1,new THREE.Color(.72,.86,.7));ph.box(...o,.38,.38,0,0,5);(keep.rail||(keep.rail=[])).push([o[0],o[1],.6])}}};
  const Bn=[1.32,1.14,.93],cr=hx('#d9cfbd'),wh=hx('#eeeeea'),brn=hx('#c2a98f'),gl=hx('#262d33');

  {const b=F('a117');if(b){const w=wall(b.p[4],b.p[5]),L=w.l,r=7,P=7.7;
    // two-storey arcade with a rounded corner; its two concrete bands project over the pavement
    const line=o=>{const a=[Q(w,-o,-33)];for(let i=0;i<=8;i++){const t=i*Math.PI/16;a.push(Q(w,r-Math.cos(t)*(r+o),-r+Math.sin(t)*(r+o)))}a.push(Q(w,57,o));return a};
    const pod=[...line(0).slice(1),Q(w,57,-33),line(0)[0]];body(pod,P);const IN=line(0),band=(y0,y1,o,k,c)=>{const O=line(o);let u=0;for(let i=0;i+1<O.length;i++){const v=wall(O[i],O[i+1]),a=v.P(0,y0);B(a[0],a[2],k).quad(a,v.P(v.l,y0),v.P(v.l,y1),v.P(0,y1),v.n,u,u+v.l,y0,y1,c);u+=v.l;const e=[IN[i],IN[i+1],O[i+1],O[i]].map(q=>[q[0],0,q[1]]),lv=(y,n)=>{const z=e.map(q=>[q[0],y,q[2]]),g=B(z[0][0],z[0][2],'plain');const up=(z[1][2]-z[0][2])*(z[2][0]-z[0][0])-(z[1][0]-z[0][0])*(z[2][2]-z[0][2])>0;if(up!=n>0)z.reverse();g.tri(z[0],z[1],z[2],[0,n,0],[0,0],[1,0],[1,1],cr);g.tri(z[0],z[2],z[3],[0,n,0],[0,0],[1,1],[0,1],cr)};lv(y0,-1);lv(y1,1)}};
    W(pod).forEach((v,i)=>{face('plain',v,0,v.l,0,P,hx('#cbbda6'),.3);if(i!=9)slab('win',v,v.l/2,5.4,.02,v.l/2,.45,.03,gl)});
    band(3.75,4.15,1.15,'band',Bn);band(4.15,4.6,1.0,'plain',hx('#9fb0c4'));band(4.6,4.95,1.15,'band',Bn);band(5.85,7.75,.7,'band',Bn);
    // terrace railing
    {const O=line(.45);for(let i=0;i+1<O.length;i++){const v=wall(O[i],O[i+1]);for(const y of[8.05,8.6])slab('prop',v,v.l/2,y,0,v.l/2,.025,.025,hx('#4d7568'));for(let s=.2;s<v.l;s+=.4)slab('prop',v,s,8.18,0,.014,.43,.014,hx('#4d7568'))}}
    // terrace housing: white parapets with recessed windows between them
    const flats=(s0,s1,d0,d1,n,k,c,ks,hw)=>{const top=8.3+n*2.95+1.9,q=rect(w,s0+.9,s1-.9,d0+.9,d1-1.25),v=walls(q,top-.05,'plain',hx('#d8d0c0'));for(let f=0;f<=n;f++){slab(k,w,(s0+s1)/2,8.3+f*2.95+.95,(d0+d1)/2,(s1-s0)/2,.95,(d1-d0)/2,c,k=='band'?1:.3);if(f==n)flat('roof',rect(w,s0+.25,s1-.25,d0+.25,d1-.25),top+.02,[1,1,1]);if(f<n)for(const e of[v[0],v[1],v[3]])grid(ks,e,.2,e.l-.2,hw*2.3,hw,[8.3+f*2.95+2.43],.52,.04)}};
    flats(19,43,-19,-3.6,4,'band',Bn,['bandwin','bandwin2'],3.3);flats(3.5,16,-20,-6,3,'band',Bn,['bandwin2','bandwin'],2.6);flats(45.6,56,-17,-2.6,3,'plain',wh,['chwin'],2.3);
    const sh=walls(rect(w,42.5,46,-15,-5.6),22.5,'plain',hx('#d2cdc2'))[0];for(let y=9.5;y<21;y+=2.95){win(sh,sh.l/2,y,.75,.42);ac(sh,sh.l/2-.6,y-.9)}
    // ground floor, west to east
    for(let i=2;i<8;i++){const v=W(pod)[i];slab('win',v,v.l/2,1.75,.04,v.l/2-.05,1.5,.03,gl);slab('prop',v,v.l/2,3.1,.08,v.l/2,.08,.04,hx('#4c7d68'))}
    const ds=[[8,13],[13.6,19],[19.6,25],[25.4,31],[31.4,37],[37.4,41.6],[42,45.6],[46,50],[50.3,56]];ds.forEach(([a,c],i)=>shop(w,a,c,3.3,(i*5+1)%16));for(const s of ds)slab('plain',w,s[0]-.2,1.8,.25,.2,1.8,.25,cr);
    sign(w,3.6,3.1,'119',.4,{w:170,font:86,color:'#ffffff',bg:'#17613f'},-.6);
    slab('plain',w,22.4,4.35,1.2,4.6,.5,.05,hx('#e8e9ea'));for(const s of[20.3,24.8])sign(w,s,4.35,'מוזלים',.85,{w:480,font:112,color:'#e0642c'},1.28);
    pic('bess',w,39.8,1.9,3.75,4.95,1.22);slab('plain',w,43.6,4.35,1.2,1.75,.62,.05,hx('#26282b'));sign(w,43.6,4.4,"שניצל'ס",.85,{w:480,font:100,color:'#d8483a'},1.28);awn(w,43.6,1.7,'#2b2c2e',3.4,1.3);
    pic('guapas',w,51,5.2,3.65,5.05,1.25);pic('chabad',w,51.2,4.9,5.75,7.85,.76);
    // 115: brown textured block beside Beit Chabad
    const q=walls(rect(w,57,L,-34,0),14.2,'plain',brn);const v=q[0];q.forEach((e,i)=>{cap(e,14.2,hx('#97806a'),.3);if(i!=2)grid(['w125c','w125b','w125a'],e,1,e.l-1,4.4,1.15,[6,8.8,11.6],.68)});for(let i=0;i<4;i++){shop(v,.5+i*4.2,4.3+i*4.2,3,(i*3+6)%16);slab('plain',v,.3+i*4.2,1.7,.2,.2,1.7,.2,hx('#c2ae95'))}slab('plain',v,v.l/2,3.75,.25,v.l/2,.4,.2,hx('#2d2f31'));sign(v,3.4,3.75,'SIGAL',.62,{w:420,font:100,color:'#e8e4da'},.48);plate(v,v.l-1,4.7,'115');for(const s of[3,9.6,14])ac(v,s,5);
    kiosk(w,9,7);clear(w,4,56);for(const[s,d]of[[-3.4,-9],[-3.6,-11.5],[-3.2,-14]]){const e=Q(w,s,d);if(roadAt(...e).d>.6){put('t2',e[0],0,e[1],s*d,1.35,new THREE.Color(.8,.9,.75));ph.box(...e,.25,.25,0,0,9)}}
    // red parasol outside the pizza place
    {const d=off(w,47.5,4);const e=w.P(47.5,0,d);solid(paint(at(new THREE.ConeGeometry(1.7,.6,8),e[0],2.65,e[2]),'#c8262c'),M.conc);slab('prop',w,47.5,1.3,d,.03,1.3,.03,hx('#cfd2d4'))}}}

  {const b=F('a125');if(b){const q=walls(b.p,15.2,'plain',brn),v=q[3],e=q[0];q.forEach((x,i)=>{cap(x,15.2,hx('#8d7863'),.25);if(i!=1){for(const y of[6.15,9,11.85])slab('plain',x,x.l/2,y,.08,x.l/2,.09,.08,hx('#97806a'))}});
    grid(['w125b','w125c','w125a'],v,.6,v.l-.6,4.5,2,[7.55,10.4,13.25],.78);for(let s=1.1;s<v.l;s+=2.15)pic('cubes',v,s,1.04,4.55,5.95);grid(['w125b'],e,1.5,e.l-1,5.4,.75,[7.55,10.4,13.25],.75);for(const[s,y]of[[3.6,6.8],[8.4,6.7],[9.6,9.6],[14.2,6.8],[17,9.6]])ac(e,s,y);ac(v,15.2,6.8);
    [[.3,4.4],[4.8,8.6],[9,12.8],[13.2,16.4]].forEach(([a,c],i)=>{if(i==2)pic('st3',v,(a+c)/2,(c-a)/2,0,3);else shop(v,a,c,3,(i*7+3)%16);slab('plain',v,c+.2,1.6,.15,.2,1.6,.15,hx('#c4ab8c'))});
    pic('madras',v,17,1.85,3.1,4.35,.16);sign(v,13.9,3.72,'הבגדים של צבי',1.1,{w:300,font:44,color:'#3f4042',bg:'#dcdad4'},.18);pic('sandl',v,11.2,1.3,3.15,4.3,.16);slab('plain',v,8.4,3.72,.08,1.4,.55,.06,hx('#23336e'));slab('plain',v,3.6,3.72,.08,3.2,.55,.06,hx('#cfccc4'));names(b,[,,,v],3.3,.8,.2);
    shop(e,9.5,14.5,2.9,9);sign(e,5,3.75,'הבגדים של צבי',1.05,{w:1000,font:84,color:'#444547',bg:'#dddbd5'},.3);sign(e,12.2,3.7,'א.א אורטופדיה',1,{w:640,font:92,color:'#1d62b4',bg:'#eceae6'},.3);awn(e,12.2,2.4,'#e7dfcf',2.95,.7);plate(e,.9,5.1,'125');clear(v,-3,24,5)}}

  {const b=F('a111');if(b){const q=walls(b.p,14.6,'plain',hx('#c4ad95')),v=q[2];q.forEach((x,i)=>{cap(x,14.6,hx('#97806a'),.3);grid(['w125b','w125c'],x,1,x.l-1,4.6,1.3,[6.4,9.2,12],.7)});for(let s=.4,i=0;s<v.l-3;s+=4.5,i++){shop(v,s+.3,s+4.2,3.1,(i*5+2)%16);slab('plain',v,s,1.7,.25,.28,1.7,.25,hx('#cdb898'))}slab('plain',v,v.l/2,4,.3,v.l/2,.5,.3,hx('#c0ab90'));plate(v,1,4.05,'111');names(b,q,3.2,.75,.65);
    // the red sculpture on the pavement
    const d=off(v,11,6.5,1.6),e=v.P(11,0,d);if(d>2){const pr=new THREE.SplineCurve([[.45,0],[.78,.35],[.86,.85],[.7,1.35],[.36,1.65],[.3,1.85],[.4,2.1],[.22,2.4],[.03,2.6]].map(p=>new THREE.Vector2(...p))).getPoints(36);solid(paint(at(new THREE.LatheGeometry(pr,48),e[0],.35,e[2]),'#a5181c'),M.conc);slab('plain',v,11,.18,d,1.2,.18,1.2,hx('#b9a68a'));ph.box(e[0],e[2],1,1,v.yaw,0,2.9);keep.push([e[0],e[2],2.6])}}}

  {const b=F('a109');if(b){const H=13.6,q=walls(b.p,H,'plain',wh),v=q[3];q.forEach((x,i)=>{cap(x,H,hx('#e2e2dc'),.25);if(i!=1)grid(['w8'],x,1,x.l-1,3.7,.8,[9.1,11.8],.8);face('sttw',x,0,x.l,4.8,6.2,hx('#e8d2b4'),1,.05);if(i!=3)grid(['strip8'],x,.5,x.l-.5,4.8,1.8,[6.75],.45)});
    const pil=[.3,3.3,7.9,12.9,17.3,20.5];for(let i=0;i<5;i++){const a=pil[i]+.35,c=pil[i+1]-.35;if(i==1)pic('st1',v,(a+c)/2,(c-a)/2,0,3.8);else if(i==2)pic('st2',v,(a+c)/2,(c-a)/2,0,3.8);else shop(v,a,c,3.8,(i*7+5)%16);pic('strip8',v,(a+c)/2,(c-a)/2,6.3,7.2)}for(const s of pil)slab('sttw',v,s,2.4,.2,.34,2.4,.22,hx('#e8d2b4'),1);
    pic('acc',v,5.6,1.9,3.85,4.8,.2);awn(v,10.4,2.1,'#e9e6de',3.72,.8);slab('plain',v,10.4,4.35,.15,2.1,.42,.06,hx('#d9a3a0'));names(b,q,3.85,.8,.3)}}

  {const b=F('kl1');if(b){const p=b.p,H=9.3,w=wall(p[2],p[3]),x=wall(p[1],p[2]),r=4.5,ar=[];for(let i=0;i<=6;i++){const t=i*Math.PI/12,u=1-Math.cos(t),k=1-Math.sin(t),c=p[2];ar.push([c[0]+(Q(w,r,0)[0]-c[0])*u+(Q(x,x.l-r,0)[0]-c[0])*k,c[1]+(Q(w,r,0)[1]-c[1])*u+(Q(x,x.l-r,0)[1]-c[1])*k])}
    const pl=[p[0],p[1],...ar,p[3]],q=walls(pl,H,'plain',wh);q.forEach((v,i)=>{cap(v,H,wh,.12);for(const y of[9.75,10.1])slab('prop',v,v.l/2,y,-.1,v.l/2,.025,.025,hx('#3f4347'));for(let s=.1;s<v.l;s+=1.1)slab('prop',v,s,9.7,-.1,.02,.45,.02,hx('#3f4347'));const n=Math.max(1,Math.round(v.l/2.5));if(v.l<2.4){if(i%2)for(const y of[5.4,7.9])win(v,v.l/2,y,.42,.75)}else for(let j=0;j<n;j++){const s=(j+.5)*v.l/n;for(const y of[5.4,7.9])win(v,s,y,.6,.75);slab('plain',v,j*v.l/n+.15,6.4,.08,.15,2.8,.1,wh)}slab('plain',v,v.l/2,3.35,.1,v.l/2,.4,.1,hx('#26282a'));if(v.l>2.4)for(let j=0;j<v.l/4-.5;j++)shop(v,j*4+.2,Math.min(v.l,j*4+3.8),2.9,(j*3+i)%16)});
    // glazed terrace of the Shibolet bakery towards Ahuza
    const y=q.reduce((o,v)=>v.l>o.l&&Math.abs(v.n[1])>=0&&v.n[2]<-.7?v:o,{l:0,n:[0,0,0]});if(y.l){let d=4.4;while(d>1.6&&[1.5,y.l/2,y.l-1].some(s=>roadAt(...Q(y,s,d)).d<1))d-=.3;const m=y.l/2,h=y.l/2-.8;if(d>1.7){slab('plain',y,m,.35,d/2,h,.35,d/2,hx('#c9b28f'));slab('glass',y,m,1.6,d-.05,h,.85,.03,[1,1,1]);slab('plain',y,m,2.55,d/2,h+.15,.1,d/2+.15,hx('#e4e2dc'));for(let s=m-h;s<=m+h+.01;s+=h/4)slab('plain',y,s,1.6,d-.05,.05,.9,.05,hx('#e4e2dc'));ph.box(...Q(y,m,d/2),h,d/2,y.yaw,0,2.6)}pic('shib',y,y.l-1.6,.95,3,4.7,.4);keep.push([...Q(y,m,d+1),6])}}}

  {const b=F('a118');if(b){const p=b.p,w=wall(p[11],p[12]),S=25,L=w.l-.2;
    walls([...p.slice(0,6),...p.slice(14)],8.6,'plain',cr).forEach(v=>{cap(v,8.6,cr,.2);if(v.l>5)grid(['w8'],v,1,v.l-1,3.6,.8,[2.2,5.6],.8)});
    // Meuhedet building: blank concrete side, long window strips to the street
    const H=14.5,q=walls(rect(w,S,L,-35,0),H,'conc',hx('#cfc6b8')),v=q[0];face('plain',v,0,v.l,0,H,hx('#e6ddcc'),.3,.02);q.forEach(x=>cap(x,H,hx('#c5bcad'),.3));for(const y of[5.7,8.9,12]){for(let s=1.9;s<v.l-1;s+=3.62)pic('meu',v,s,1.8,y-.75,y+.75,.05);slab('plain',v,v.l/2,y-1,.35,v.l/2,.14,.35,hx('#d8cfbf'))}
    const n=Math.floor(v.l/5);for(let i=0;i<n;i++)shop(v,i*5+.3,i*5+4.7,3.2,(i*3+7)%16);slab('plain',v,v.l/2,3.75,.6,v.l/2,.35,.6,hx('#4b4742'));const e=q[3];pic('mab',e,e.l-4.6,3.4,11.9,13.4,.06,[1.4,1.35,1.3]);pic('mab',v,4.4,2.6,13.05,14.2,.07);const z=q[2];if(z)grid(['w8'],q[1],2,q[1].l-1,4,.8,[5.7,8.9,12],.8);names(b,{11:v},3.35,.8,1.25,/נונה|90|Optic/);
    // Maccabi sign on the office block behind
    {const o=D.b.find(q=>q.n=='מרכז פוזין'&&q.l==7),r=o&&blds.find(q=>Math.hypot(q.cx-227,q.cz-198)<12&&q.H>15);if(r){const v=wall(o.p[2],o.p[3]);sign(v,v.l/2,r.H-1.7,'מכבי',2.1,{w:360,font:112,color:'#2156a8',bg:'#e6e1d6'},.3)}}
    // shop row
    const o=walls(rect(w,.2,S,-13,0),4.3,'plain',hx('#d8d0c2'))[0],R=[[3.8,7.5,'shutr'],[7.7,11.3,0],[11.5,15,'shutr'],[15.2,21.5,'shutr'],[21.7,24.7,0]];cap(o,4.3,hx('#b9b0a2'),.12);shop(w,.6,3.5,2.8,12);R.forEach(([a,c,k],i)=>{if(k&&i<3)pic(k,w,(a+c)/2,(c-a)/2-.1,0,2.8,.05,i?[1,1,1]:[1.7,1.65,1.55]);else shop(w,a+.1,c-.1,2.8,(i*5+4)%16);slab('plain',w,(a+c)/2,3.65,.42,(c-a)/2-.03,.72,.1,hx('#efece4'))});
    pic('dak90',w,18.35,3.1,2.95,4.35,.54);pic('nona',w,13.25,1.72,2.95,4.35,.54);pic('madia',w,23.2,1.47,2.95,4.35,.54);sign(w,9.5,3.78,'פלאפל נונה',1.05,{w:430,font:80,color:'#c22a23',bg:'#f0b52c'},.55);sign(w,5.65,3.65,'אחוזת השווארמה',1.25,{w:370,font:50,color:'#f2ece2',bg:'#54403a'},.55);sign(w,2,3.6,'Opticana',.7,{w:480,font:96,color:'#2b2d30',bg:'#e9e6df'},.12);
    for(const[s,h,c]of[[18.35,3,'#e3ddcf'],[13.25,1.7,'#c98c86'],[9.5,1.75,'#9c2f2c'],[5.65,1.8,'#a02a2a']])awn(w,s,h,c,2.86,.85);
    // mint perforated fence along the kerb
    for(let s=2;s<15;s+=2){let d=1;while(d<13&&roadAt(...Q(w,s+1,d+.3)).d>=.4)d+=.3;if(d<2.5||d>12)continue;const f=wall(Q(w,s,d),Q(w,s+2,d)),g=wall(Q(w,s+2,d),Q(w,s,d));pic('fence',f,1,.97,.12,1.15,.02);pic('fence',g,1,.97,.12,1.15,.02);slab('plain',f,0,.6,0,.04,.62,.04,hx('#7fb8a6'));ph.box(...Q(w,s+1,d),1,.06,w.yaw,0,1.15);(keep.rail||(keep.rail=[])).push(Q(w,s+1,d))}
    clear(w,1,26,3.8)}}

  {const b=F('a112');if(b){const q=walls(b.p,5.3,'conc',hx('#b9b8b0')),w=q[2];cap(w,5.3,hx('#aeada5'),.12);for(let i=0;i<10;i++){const s=.35+i*3.55;slab('conc',w,s,2.1,.3,.3,2.1,.3,hx('#c1c0b8'));if(i<9)(i>3?shop(w,s+.35,s+3.2,3.6,(i*5+6)%16):slab('win',w,s+1.78,1.85,.03,1.42,1.8,.03,gl))}slab('conc',w,w.l/2,4.65,.35,w.l/2,.5,.35,hx('#b9b8b0'));
    sign(w,5.6,4.65,'bank hapoalim',.62,{w:860,font:92,color:'#27313c'},.74);sign(w,1.9,4.65,'פועלים',.6,{w:420,font:96,color:'#27313c'},.74);pic('poal',w,10.4,1.55,4.35,4.95,.73,[1.35,1.25,1.2]);for(const s of[2.1,5.7]){slab('plain',w,s,1.6,.08,.5,1.5,.03,hx('#6f1f23'))}
    slab('plain',w,26,3.9,.8,6.2,1.05,.12,hx('#e3e5e6'));sign(w,27.4,4.1,'Carrefour',1.05,{w:560,font:104,color:'#1f4fa3'},.95);sign(w,24.2,4.05,'city',.8,{w:260,font:104,color:'#4b8f3d'},.95);for(const s of[20.2,31.8])slab('plain',w,s,2.2,.8,.16,2.2,.16,hx('#e3e5e6'));plate(w,.9,3.9,'112');names(b,q,3.15,.7,.7,/מגה|פועלים/);kiosk(w,38.5,2.5);ficus(w,2,32)}}

  {const b=F('a110');if(b){const q=walls(b.p,4.1,'plain',hx('#c9beb0')),w=q[8],pk=hx('#d8a596'),v=walls(rect(w,.05,19,-17,.02),11.3,'plain',pk);v.forEach((x,i)=>{cap(x,11.3,hx('#cf9c8c'),.15);if(i!=2){grid(['pk1','pk2'],x,.3,x.l-.3,3.75,1.75,[7.25,9.8],.88);grid(['pk2'],x,.3,x.l-.3,3.75,1.75,[4.9],.7)}for(const y of[6.05,8.6])slab('plain',x,x.l/2,y,.14,x.l/2,.09,.14,hx('#a4584a'))});for(const s of[4,11.7])ac(v[0],s,6.6);
    for(let s=.3,i=0;s<w.l-3;s+=3.95,i++){shop(w,s,s+3.6,3,(i*7+1)%16);awn(w,s+1.8,1.75,['#7a5a48','#8d2f2c','#37504a','#b9ae98'][i%4],3.05,.8)}plate(w,.7,3.5,'110');names(b,q,3.2,.75,.2);ficus(w,1,31)}}
}
