// Raanana landmarks, modelled by hand from openly licensed photographs (Wikimedia Commons / PikiWiki, see README).
// Footprints come from OpenStreetMap; heights are estimated from the photographs unless the map states them.
import * as THREE from 'three';
import * as T from './textures.js';
import {paint,merge} from './kit.js';
import {facades} from './facades.js';
export const LMH={hall:9.7,syn:7.2,water:5.2,tank:4.2,yad:9.6,yadtop:14.5};
const V=THREE.Vector3,hx=h=>{const c=new THREE.Color(h);return[c.r,c.g,c.b]};
export function landmarks({scene,D,B,M,ph,put,keep,blds,roadAt,inPoly,nameQuad}){
  const marks=[],solid=(g,m)=>{const q=new THREE.Mesh(g,m);q.castShadow=q.receiveShadow=true;q.matrixAutoUpdate=false;scene.add(q);return q};
  const at=(g,x,y,z,ry=0,rx=0,rz=0)=>g.applyMatrix4(new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(rx,ry,rz,'YXZ')).setPosition(x,y,z));
  // Frame of one wall: s along the wall (left to right seen from outside is decreasing s), d outward
  const wall=(a,c)=>{const l=Math.hypot(c[0]-a[0],c[1]-a[1]),ux=(c[0]-a[0])/l,uz=(c[1]-a[1])/l,n=[uz,0,-ux],yaw=Math.atan2(-uz,ux);return{l,n,yaw,ry:Math.atan2(n[0],n[2]),P:(s,y,d=0)=>[a[0]+ux*s+uz*d,y,a[1]+uz*s-ux*d]}};
  const ccw=p=>{let s=0;for(let i=0;i<p.length;i++){const a=p[i],b=p[(i+1)%p.length];s+=a[0]*b[1]-b[0]*a[1]}return s>0?p:[...p].reverse()};
  const face=(k,w,s0,s1,y0,y1,col=[1,1,1],sc=.5,d=0)=>{const a=w.P(s0,y0,d);B(a[0],a[2],k).quad(a,w.P(s1,y0,d),w.P(s1,y1,d),w.P(s0,y1,d),w.n,s0*sc,s1*sc,y0*sc,y1*sc,col)};
  const slab=(k,w,s,y,d,hw,hh,hd,col,sc)=>{const c=w.P(s,y,d);B(c[0],c[2],k).box(...c,hw,hh,hd,w.yaw,col,sc)};
  const flat=(k,p,y,col)=>{const b=B(p[0][0],p[0][1],k);for(const t of THREE.ShapeUtils.triangulateShape(p.map(q=>new THREE.Vector2(...q)),[])){const v=t.map(i=>[p[i][0],y,p[i][1]]);if((v[1][2]-v[0][2])*(v[2][0]-v[0][0])-(v[1][0]-v[0][0])*(v[2][2]-v[0][2])<0)v.reverse();b.tri(...v,[0,1,0],...v.map(a=>[a[0]/4,a[2]/4]),col)}};
  const win=(w,s,y,hw,hh,fr='#d8d6cf',d=0)=>{slab('plain',w,s,y,d+.03,hw+.09,hh+.09,.06,hx(fr));slab('win',w,s,y,d+.07,hw,hh,.05,hx('#26323a'));slab('plain',w,s,y,d+.11,.025,hh,.03,hx(fr))};
  const text=(w,s,y,d,str,h,o={})=>{const W=o.w||1024,t=T.label(str,{...o,w:W}),m=new THREE.Mesh(new THREE.PlaneGeometry(h*W/128,h),new THREE.MeshStandardMaterial({map:t,alphaTest:o.bg?0:.45,roughness:.6}));m.position.set(...w.P(s,y,d));m.rotation.y=w.ry;m.receiveShadow=true;scene.add(m)};
  const arch=(w,h,dep)=>{const s=new THREE.Shape(),r=w/2;s.moveTo(-r,0);s.lineTo(r,0);s.lineTo(r,h-r);s.absarc(0,h-r,r,0,Math.PI);s.lineTo(-r,0);return new THREE.ExtrudeGeometry(s,{depth:dep,bevelEnabled:false,curveSegments:14})};
  const archAt=(w,s,y,ww,h,d,dep,hex,mat)=>{const p=w.P(s,y,d);solid(paint(at(arch(ww,h,dep),...p,w.ry),hex),mat)};
  const F=k=>D.b.find(b=>b.k==k),near=(p,q)=>Math.hypot(p[0]-q[0],p[1]-q[1])<1.2,C=p=>[p.reduce((s,q)=>s+q[0],0)/p.length,p.reduce((s,q)=>s+q[1],0)/p.length];
  const toStreet=(x,z,n)=>{let m=1e9;for(const r of D.r)if(r.n==n)for(let i=1;i<r.p.length;i++){const[a,b]=[r.p[i-1],r.p[i]],dx=b[0]-a[0],dz=b[1]-a[1],t=Math.max(0,Math.min(1,((x-a[0])*dx+(z-a[1])*dz)/(dx*dx+dz*dz||1)));m=Math.min(m,Math.hypot(x-a[0]-t*dx,z-a[1]-t*dz))}return m};
  // the longest wall whose outside is closest to the street called n
  const front=(b,min=5,name)=>{let m=1e9,o=null;const p=b.p;for(let i=0;i<p.length;i++){const a=p[i],c=p[(i+1)%p.length],l=Math.hypot(c[0]-a[0],c[1]-a[1]);if(l<min)continue;const w=wall(a,c),q=w.P(l/2,0,4),d=name?toStreet(q[0],q[2],name):roadAt(q[0],q[2]).d;if(d<m){m=d;o=w}}return o};

  facades({D,B,M,ph,blds,nameQuad,wall,face,slab,flat,win,text,archAt,solid,at,hx,put,keep,roadAt});

  { // ---- City hall: white glazed brick, grey portal, clock above the lettering
    const b=F('hall');if(b){const A=[463.4,318],E=[478.4,322],G=[474.8,335.3],K=[459.8,331.3],p=[A,E,G,K],W=p.map((q,i)=>wall(q,p[(i+1)%4])),H=LMH.hall,y0=1.5,w=W[0],mid=w.l/2;
      W.forEach((v,i)=>{face('clad',v,0,v.l,0,y0,[.95,.93,.88],.4,.05);face('brick',v,0,v.l,y0,H,[1,1,1],.8);slab('plain',v,v.l/2,H+.05,0,v.l/2+.12,.13,.14,hx('#e6e3da'));slab('plain',v,v.l/2,y0+3.95,.03,v.l/2,.09,.05,hx('#dedbd1'));if(i)for(const f of[1.9,5.6])for(let s=1.8;s<v.l-1;s+=2.7)win(v,s,y0+f,.55,.7,'#4a5054')});
      flat('roof',p,H,[1,1,1]);
      for(let i=0;i<5;i++)win(w,mid+(i-2)*2.75,y0+5.65,.58,.6,'#3f464b');for(const s of[-5.4,5.4])win(w,mid+s,y0+1.9,.55,.75,'#3f464b');
      slab('plain',w,mid,y0+1.95,.06,1.95,1.95,.1,hx('#8d9094'));slab('plain',w,mid,y0+3.45,.17,1.6,.32,.05,hx('#5e6266'));for(const s of[-1,0,1])slab('plain',w,mid+s*1.05,y0+1.5,.15,.49,1.5,.05,hx('#74797e'));for(let i=0;i<4;i++)archAt(w,mid+(i-1.5)*.78,y0+1.65,.26,.95,.19,.03,'#1c2226',M.win);
      text(w,mid,y0+4.45,.06,'עיריית רעננה',.8,{w:700,font:88});{const d=new THREE.Mesh(new THREE.CylinderGeometry(.46,.46,.08,32).rotateX(Math.PI/2),new THREE.MeshStandardMaterial({color:0xf2f0ea,roughness:.4}));d.position.set(...w.P(mid,y0+7.25,.06));d.rotation.y=w.ry;scene.add(d);for(const[a,l]of[[-1.0,.2],[1.05,.33]]){const g=new THREE.BoxGeometry(.05,l,.02).translate(0,l/2,0).rotateZ(-a);solid(paint(at(g,...w.P(mid,y0+7.25,.12),w.ry),'#15181a'),M.prop)}const g=paint(new THREE.TorusGeometry(.46,.035,8,36),'#30363a');solid(at(g,...w.P(mid,y0+7.25,.1),w.ry),M.prop)}
      // steps, landing and planters
      const st=(s,d,hw,hd,h,col='#c9c3b5')=>{const c=w.P(s,h/2,d);B(c[0],c[2],'clad').box(...c,hw,h/2,hd,w.yaw,hx(col),.5);ph.box(c[0],c[2],hw,hd,w.yaw,0,h)};st(mid,.9,2.6,.9,y0);for(let i=0;i<8;i++)st(mid,2+i*.38,2.6,.2,y0-(i+1)*.166);
      for(const s of[-1,1]){st(mid+s*5.1,3.4,2.3,1.5,.95,'#d8cfba');slab('soil',w,mid+s*5.1,.97,3.4,2.15,.03,1.35,[1,1,1]);for(let i=0;i<4;i++){const q=w.P(mid+s*(3.5+i*1.1),0,3.4);put('t4',q[0],.85,q[2],i,.75,new THREE.Color(.8,1,.75))}for(let k=0;k<4;k++)slab('prop',w,mid+s*2.65,.9+y0*(1-k/3.6),1.6+k*1.05,.03,.45,.03,hx('#c4c8ca'))}
      for(const s of[-3.6,3.6]){const q=w.P(mid+s,0,6.2);put('t2',q[0],0,q[2],s,1.35,new THREE.Color(.95,1,.9));ph.box(q[0],q[2],.25,.25,0,0,9)}
      ['#e9731f','il','#e9731f'].forEach((f,i)=>{const s=mid+5.6+i*1.1;slab('prop',w,s,3.6,5.6,.035,3.6,.035,hx('#c9cdd0'));const fl=(y,h,c,d=5.6)=>slab('plain',w,s-.62,y,d,.58,h,.012,hx(c));if(f=='il'){fl(6.6,.42,'#f7f7f5');for(const y of[6.88,6.32])for(const d of[5.585,5.615])fl(y,.06,'#1c4fa0',d);for(const r of[0,Math.PI])for(const dd of[5.58,5.62]){const g=paint(new THREE.TorusGeometry(.13,.014,4,3),'#1c4fa0');solid(at(g,...w.P(s-.62,6.6,dd),w.ry,0,r+Math.PI/2),M.prop)}}else fl(6.6,.42,f)});
      text(w,mid+2.4,y0+3.2,.12,'103',.42,{w:150,font:86,color:'#ffffff',bg:'#17613f'});
      const q=w.P(mid,0,5);const v=w.P(mid,0,13);keep.push([q[0],q[2],9],[v[0],v[2],5.5],[w.P(mid,0,19)[0],w.P(mid,0,19)[2],4.5]);const c=C(p);marks.push({x:c[0],z:c[1],n:'עיריית רעננה'})}}

  { // ---- Great Synagogue: cream render, arched windows to the street, pink stone portal, domed apse
    const b=F('syn');if(b){const p=[[490.6,325.3],[512.5,331.2],[508.9,344.4],[487,338.6]],[N,E,S,W]=p.map((q,i)=>wall(q,p[(i+1)%4])),H=LMH.syn,cr=hx('#e9e2d0');
      for(const v of[N,E,S,W]){face('plain',v,0,v.l,0,H,cr,.35);slab('plain',v,v.l/2,H+.2,-.1,v.l/2,.25,.14,hx('#d8d0bd'))}flat('roof',p,H,[1,1,1]);
      for(const v of[N,S]){for(let i=0;i<6;i++){const s=6.8+i*2;archAt(v,s,1.5,1.35,4.7,.0,.09,'#f1ede2',M.conc);archAt(v,s,1.6,1.05,4.45,.06,.06,'#2a363c',M.win)}for(let i=0;i<4;i++)win(v,v===N?1.5+i*1.05:v.l-1.5-i*1.05,3,.26,1.15,'#f1ede2')}
      const m=W.l/2;for(const e of[-1,1])for(let i=0;i<3;i++)win(W,m+e*(3.7+i*1.0),3,.26,1.15,'#f1ede2');
      const pk=hx('#dcbfae');slab('clad',W,m,5,.35,2.9,5,.75,pk,.25);for(let i=0;i<8;i++)slab('plain',W,m,1.2+i*1.15,1.11,2.9,.015,.01,hx('#a88c7e'));for(const s of[-1.75,0,1.75]){archAt(W,m+s,.05,1.45,3.2,1.06,.1,'#c9a592',M.conc);archAt(W,m+s,.05,1.2,2.95,1.12,.08,'#1d1a19',M.win)}for(const s of[-1.4,1.4])slab('win',W,m+s,7.4,1.1,.22,.6,.05,hx('#20282c'));
      text(W,m,4.15,1.24,'זה השער לה׳ צדיקים יבואו בו',.52,{w:1350,font:80});text(W,m+4.9,5.25,.14,'בית הכנסת הגדול',.42,{w:760,font:80,color:'#f4f4f0',bg:'#1d4fa3'});text(N,5.2,3.1,.05,'101',.42,{w:150,font:86,color:'#ffffff',bg:'#17613f'});
      const e=E.P(E.l/2,0,0);solid(at(paint(new THREE.CylinderGeometry(2.3,2.3,3,24,1,false),'#efe9da'),e[0],1.5,e[2]),M.conc);solid(at(paint(new THREE.SphereGeometry(2.3,28,14,0,6.2832,0,Math.PI/2),'#efe9da'),e[0],3,e[2]),M.conc);ph.box(e[0],e[2],2,2,E.yaw,0,4.6);solid(at(paint(new THREE.CylinderGeometry(.55,.55,.1,24).rotateX(Math.PI/2),'#222b30'),...E.P(E.l/2,6.1,.05),E.ry),M.win);
      const f=W.P(m,0,4);keep.push([f[0],f[2],5]);const c=C(p);marks.push({x:c[0],z:c[1],n:'בית הכנסת הגדול',dy:24})}}

  { // ---- Water tower (30 m in the map) and the round reservoir beside it
    const b=F('water');if(b){const[x,z]=C(b.p),R=Math.max(...b.p.map(q=>Math.hypot(q[0]-x,q[1]-z))),g=[],c='#cfccc4',add=(q,h=c)=>g.push(paint(q,h)),ring=(r,y,h,t)=>add(new THREE.LatheGeometry([[r-t,y],[r,y],[r,y+h],[r-t,y+h],[r-t,y]].map(q=>new THREE.Vector2(...q)),40));
      add(new THREE.CylinderGeometry(R,R,5.2,48).translate(0,2.6,0),'#dedbd3');ring(R+.18,4.75,.5,.6);const r0=R-.7,r1=4.05,y0=5.2,y1=20.6,rr=y=>r0+(r1-r0)*(y-y0)/(y1-y0);
      for(let i=0;i<10;i++){const a=i*Math.PI/5,L=Math.hypot(y1-y0,r0-r1),q=new THREE.BoxGeometry(.5,L,.62);q.rotateZ(Math.atan2(r0-r1,y1-y0));q.translate((r0+r1)/2,(y0+y1)/2,0);q.rotateY(a);add(q)}
      for(const y of[10.2,15.4])ring(rr(y)+.25,y,.45,.5);ring(r1+.35,y1-.5,.6,.7);add(new THREE.LatheGeometry([[0,19.9],[3.4,20.3],[4.75,21.4],[4.85,21.5],[4.85,28.2],[4.95,28.25],[4.95,28.6],[3,29.1],[0,29.4]].map(q=>new THREE.Vector2(...q)),48),'#d4d0c8');
      for(const[a,b_,h]of[[0,0,4],[.5,.3,2.4],[-.6,.2,1.8]])add(new THREE.CylinderGeometry(.04,.05,h,6).translate(a,29.2+h/2,b_),'#7c8185');for(let i=0;i<30;i++)add(new THREE.BoxGeometry(.4,.03,.03).translate(0,5.4+i*.5,rr(5.4+i*.5)-.7),'#8f9497');
      const m=merge(g);m.translate(x,0,z);solid(m,M.conc);const p=[];for(let i=0;i<16;i++)p.push([x+Math.cos(i*.3927)*4.85,z+Math.sin(i*.3927)*4.85]);ph.add(p,20.3,29);marks.push({x,z,n:'מגדל המים'})}
    const t=F('tank');if(t){const[x,z]=C(t.p),R=Math.max(...t.p.map(q=>Math.hypot(q[0]-x,q[1]-z)));solid(merge([paint(at(new THREE.CylinderGeometry(R,R,4.2,56),x,2.1,z),'#d6d3ca'),paint(at(new THREE.TorusGeometry(R,.16,6,56).rotateX(Math.PI/2),x,4.1,z),'#bfbbb1')]),M.conc)}}

  { // ---- Clock tower on the roof of the El-Ram centre: blue steel arches, ribbed silver column, hanging cone
    const x=587.6,z=298.8,b=blds.find(q=>inPoly(q.p,x,z)),y=b?b.H:0,g=[],blue='#4f86c6',add=(q,h)=>g.push(paint(q,h)),sp=1.75,top=15.2;
    for(const d of[-1.25,1.25]){for(const s of[-1,1])add(new THREE.CylinderGeometry(.2,.2,top,14).translate(d,top/2,s*sp),blue);add(new THREE.TorusGeometry(sp,.2,12,28,Math.PI).rotateY(Math.PI/2).translate(d,top,0),blue)}
    for(const h of[2.5,6.5,9.8,14.6])for(const s of[-1,1])add(new THREE.CylinderGeometry(.09,.09,2.5,8).rotateZ(Math.PI/2).translate(0,h,s*sp),blue);
    const pr=[];for(let i=0;i<=108;i++)pr.push(new THREE.Vector2(1.12+(i%2?.07:0),.3+i*.0885));add(new THREE.LatheGeometry(pr,36),'#b4b8ba');add(new THREE.BoxGeometry(3.6,.3,4.4).translate(0,.15,0),'#cfcac0');
    add(new THREE.BoxGeometry(2.7,2.9,2.9).translate(0,11.4,0),'#e9e7e0');add(new THREE.ConeGeometry(.62,1.9,4).rotateX(Math.PI).translate(0,15,0),'#6b5633');add(new THREE.CylinderGeometry(.03,.03,1.1,6).translate(0,16.4,0),'#444');add(new THREE.CylinderGeometry(.025,.025,1.8,6).translate(0,17.8,0),'#555');
    for(const s of[-1,1])for(const d of[-.9,.9])for(const h of[9.2,11.6])add(new THREE.BoxGeometry(.3,1.7,.2).translate(d,h,s*(sp+.55)),'#d6d4cb');
    const yaw=-Math.atan2(16,60),m=merge(g);at(m,x,y,z,yaw);solid(m,M.prop);const dt=T.dial(),dm=new THREE.MeshStandardMaterial({map:dt,emissive:0xffffff,emissiveMap:dt,emissiveIntensity:.18,roughness:.5});
    for(const[a,o]of[[Math.PI/2,1.36],[-Math.PI/2,1.36],[0,1.46],[Math.PI,1.46]]){const f=new THREE.Mesh(new THREE.PlaneGeometry(2.6,2.8),dm);f.position.set(x+Math.sin(a+yaw)*o,y+11.4,z+Math.cos(a+yaw)*o);f.rotation.y=a+yaw;scene.add(f)}ph.box(x,z,1.3,1.8,yaw,y,y+13);marks.push({x,z,n:'מגדל השעון'})}

  { // ---- Yad Labanim: pale stone blocks with small square windows and one leaning wall
    const b=F('yad'),u=F('yadtop'),st=hx('#efe7d6');if(b){const p=ccw(b.p),H=LMH.yad;let ent=null,em=1e9;p.forEach((a,i)=>{const w=wall(a,p[(i+1)%p.length]);face('clad',w,0,w.l,0,H,st,.25);slab('plain',w,w.l/2,H+.35,-.12,w.l/2+.02,.36,.13,hx('#e3dac7'));const n=Math.floor((w.l-1.6)/2.9);for(const y of[4.3,7.2])for(let j=0;j<n;j++)win(w,(w.l-(n-1)*2.9)/2+j*2.9,y,.42,.55,'#8e8a80');if(w.l>8){const q=w.P(w.l/2,0,0),d=Math.hypot(q[0]+9,q[2]-250);if(d<em){em=d;ent=w}}});flat('roof',p,H,[1,1,1]);
      if(ent){const m=ent.l/2,hw=Math.min(5,m-.6);slab('win',ent,m,1.45,.05,hw,1.4,.06,hx('#3a3527'));for(let s=-hw;s<=hw+.01;s+=hw/3)slab('plain',ent,m+s,1.45,.12,.07,1.45,.07,hx('#b9b4a6'));text(ent,m,3.3,.1,'מרכז קהילתי - יד לבנים רעננה',.85,{w:1300,font:84});for(let i=0;i<3;i++){const c=ent.P(m,0,1+i*.55);B(c[0],c[2],'plain').box(c[0],.24-i*.08,c[2],hw+1,.24-i*.08,.3,ent.yaw,hx('#e3b93a'));ph.box(c[0],c[2],hw+1,.3,ent.yaw,0,.48-i*.16)}const q=ent.P(m,0,4);keep.push([q[0],q[2],6])}
      const c=C(p);marks.push({x:c[0],z:c[1],n:'יד לבנים'})}
    if(u){const p=ccw(u.p),H=LMH.yadtop,c=C(p),q=p.map(a=>[c[0]+(a[0]-c[0])*.86,c[1]+(a[1]-c[1])*.86]);for(let i=0;i<p.length;i++){const w=wall(p[i],p[(i+1)%p.length]),a=p[i],e=p[(i+1)%p.length],f=q[(i+1)%p.length],g=q[i];B(...a,'clad').quad([a[0],0,a[1]],[e[0],0,e[1]],[f[0],H,f[1]],[g[0],H,g[1]],w.n,0,w.l*.25,0,H*.25,st)}flat('roof',q,H,[1,1,1])}}

  { // ---- War memorial (1949), Ahuza 157: stone obelisk in front of the central youth house
    const b=D.b.find(q=>/^בית הנוער המרכזי/.test(q.n||''));const w=b&&front(b,8,'אחוזה');if(w){const o=w.P(w.l/2,0,13),[x,,z]=o,s=hx('#cdbfa3'),yaw=w.yaw;if(roadAt(x,z).d>1.5){B(x,z,'clad').box(x,.95,z,1.15,.95,1.15,yaw,s,.3);const p=(h,y)=>[[-h,-h],[h,-h],[h,h],[-h,h]].map(([a,d])=>[x+a*Math.cos(yaw)+d*Math.sin(yaw),y,z-a*Math.sin(yaw)+d*Math.cos(yaw)]),A=p(.62,1.9),E=p(.36,9);for(let i=0;i<4;i++){const j=(i+1)%4,n=new V((A[i][0]+A[j][0])/2-x,.1,(A[i][2]+A[j][2])/2-z).normalize().toArray();B(x,z,'clad').quad(A[i],A[j],E[j],E[i],n,0,.8,0,5,s);B(x,z,'clad').tri([x,9.15,z],E[j],E[i],n,[0,0],[1,0],[0,1],s)}
          text(w,w.l/2,3.4,13.64,' ',1.9,{w:70,bg:'#e9e4d8'});{const g=[];for(const[r,l,y]of[[0,.9,8.75],[.6,.55,8.75],[-.6,.55,8.75],[.75,.45,9.0],[-.75,.45,9.0]])g.push(paint(new THREE.SphereGeometry(1,8,6).scale(.07,l/2,.05).translate(0,l/2,0).rotateZ(r).translate(0,y,.42),'#4b4a3a'));const m=merge(g);at(m,x,0,z,w.ry);solid(m,M.prop)}ph.box(x,z,1.15,1.15,yaw,0,1.9);ph.box(x,z,.5,.5,yaw,1.9,9);keep.push([x,z,5]);marks.push({x,z,n:'אנדרטת הנופלים'})}}}
  for(const[k,n]of[['מרכז פוזין','מרכז פוזין'],['תיכון אוסטרובסקי','תיכון אוסטרובסקי'],['דואר - היחידה המרכזית רעננה','דואר'],['קופת חולים כללית','קופ״ח כללית']]){const b=D.b.find(q=>q.n==k);if(b){const c=C(b.p);marks.push({x:c[0],z:c[1],n})}}
  return marks}
