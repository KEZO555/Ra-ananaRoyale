// Six real buildings on Ahuza between the town hall and the clock tower. Shapes follow the photographs; windows, signs and
// stone are cut from them (tools/cut_patches.py). Photos: nadavs23 / Mapillary, CC BY-SA 4.0. Heights are estimates.
import * as THREE from 'three';
import {paint} from './kit.js';
import {signStyle} from './names.js';
import {facades2,FACADES2} from './facades2.js';
export const FACADES=[['mish',570,293],['tower',637,292],['w97',526,341],['n95',569,342],['row',613,353],['kiosk',605,301],...FACADES2];
const CELL=['tw_win','tw_shop','cyl','vent','bm_win','bm_sq','bm_block','bm_top','wh_win','wh_sq','shut','yellow','red','guy','anise','nekuda'];
export function facades({D,B,M,ph,blds,nameQuad,wall,face,slab,flat,win,text,archAt,solid,at,hx,put,keep,roadAt}){
  const F=k=>D.b.find(b=>b.f==k),W=p=>p.map((a,i)=>wall(a,p[(i+1)%p.length])),mid=p=>[p.reduce((s,q)=>s+q[0],0)/p.length,p.reduce((s,q)=>s+q[1],0)/p.length];
  const body=(p,H)=>{ph.add(p,0,H,{b:1});const[cx,cz]=mid(p);blds.push({p,H,cx,cz});flat('roof',p,H-.05,[1,1,1])};
  // a photo patch on a wall, centred at s, from y0 to y1
  const pic=(k,w,s,hw,y0,y1,d=.05,c=[1,1,1],f0=0,f1=1)=>{const i=CELL.indexOf(k),e=.006,U=i%4/4,v=1-(i>>2)/4,ua=U+e+(.25-2*e)*f0,ub=U+e+(.25-2*e)*f1,a=w.P(s-hw,y0,d);B(a[0],a[2],'pic').quad(a,w.P(s+hw,y0,d),w.P(s+hw,y1,d),w.P(s-hw,y1,d),w.n,ua,ub,v-.25+e,v-e,c)};
  const shop=(w,s0,s1,h,i,d=.04)=>{const a=w.P(s0,0,d),u=(i%4)/4,v=1-(i>>2)/4;B(a[0],a[2],'shop').quad(a,w.P(s1,0,d),w.P(s1,h,d),w.P(s0,h,d),w.n,u,u+.25,v-.25,v-.055,[1,1,1])};
  const cap=(v,H,c,h=.18)=>slab('plain',v,v.l/2,H+h,-.1,v.l/2+.05,h,.16,c);
  // names of mapped businesses, except those whose photographed sign is already there
  const names=(b,ws,y,h,d,skip=/^$/)=>{for(const[i,l]of Object.entries(b.S||{})){const w=ws[i];if(!w)continue;const n=l.filter(q=>!skip.test(q[1].n)).sort((x,y)=>x[0]-y[0]),step=w.l/Math.max(1,n.length);n.forEach(([s0,q],j)=>{const hw=Math.min(h*2.65,step*.46,w.l*.46),hh=hw/2.65,s=Math.min(w.l-hw,Math.max(hw,n.length>1?(j+.5)*step:s0)),a=w.P(s-hw,0,d),c=w.P(s+hw,0,d);nameQuad([a[0],a[2]],[c[0],c[2]],w.n,y,y+hh,{n:q.n,...signStyle(q.n,q.k)})})}};
  const grid=(k,w,s0,s1,step,hw,ys,hh)=>{const n=Math.max(1,Math.round((s1-s0)/step));for(let i=0;i<n;i++)for(const y of ys)pic(k,w,s0+(i+.5)*(s1-s0)/n,hw,y-hh,y+hh)};
  const bm=hx('#f3e9d8'),BS=hx('#ecd9bb'),TS=hx('#ecd8c2'),dark=hx('#2a2c2e'),wh=hx('#f1f1ee');
  // photos: tall date palms on the pavement here instead of shade trees; the small-shop row stands open
  const palms=(w,s0,s1,step,d=4.2)=>{for(let s=s0-4;s<s1+4;s+=5)for(const e of[3,8,13]){const q=w.P(s,0,e);keep.push([q[0],q[2],4.2])}if(step)for(let s=s0;s<=s1;s+=step){let k=d;while(k>1.5&&roadAt(w.P(s,0,k)[0],w.P(s,0,k)[2]).d<.7)k-=.4;const q=w.P(s,0,k);if(k>1.6){put('t2',q[0],0,q[2],s,1.2,new THREE.Color(.8,.92,.8));ph.box(q[0],q[2],.25,.25,0,0,9)}}};
  { // Beit Mishorim, Ahuza 96: beige stone, rounded corner with a glazed drum above, tall arch, lower west wing
    const b=F('mish');if(b){const w=wall(b.p[0],b.p[1]),e=b.p[6],Lo=10.3,H=16.6,cut=34,q=s=>{const v=w.P(s,0);return[v[0],v[2]]},bk=[e[0]+(q(cut)[0]-b.p[0][0]),e[1]+(q(cut)[1]-b.p[0][1])],r=4.2;
      const ex=(e[0]-b.p[0][0])/28.27,ez=(e[1]-b.p[0][1])/28.27,c=[q(r)[0]+ex*r,q(r)[1]+ez*r],arc=[];for(let i=0;i<=8;i++){const a=i*Math.PI/16;arc.push([c[0]-Math.cos(a)*(q(r)[0]-b.p[0][0])-Math.sin(a)*ex*r,c[1]-Math.cos(a)*(q(r)[1]-b.p[0][1])-Math.sin(a)*ez*r])}
      const tall=[...arc,q(cut),bk,e],low=[q(cut),b.p[1],b.p[2],b.p[3],b.p[4],b.p[5],bk];body(tall,H);body(low,Lo);palms(w,2,52,7.5);
      // the planted hedge along the median
      for(let s=-44;s<54;s+=1.25){let m=0,o=null;for(let d=9;d<26;d+=.5){const q=w.P(s,0,d),e=roadAt(q[0],q[2]);if(e.d>m){m=e.d;o=q}}if(o&&m>1.1&&m<4)put('t4',o[0],0,o[2],s,.62,new THREE.Color(.75,.95,.7))}
      W(tall).forEach((v,i)=>{face('sttw',v,0,v.l,0,i<8?Lo:H,BS,1);if(i<8){pic('cyl',v,v.l/2,v.l/2,Lo+.5,H-.5,-.15,[1,1,1],(7-i)/8,(8-i)/8);face('sttw',v,0,v.l,Lo,Lo+.55,BS,1);face('sttw',v,0,v.l,H-.55,H+1.1,BS,1);if(i%2)pic('bm_sq',v,v.l/2,.42,5.7,6.7);shop(v,0,v.l,3.1,3)}else cap(v,H,bm)});
      W(low).forEach((v,i)=>{if(i==6)return;face('sttw',v,0,v.l,0,Lo,BS,1);cap(v,Lo,bm);if(i){grid('bm_win',v,1,v.l-1,4.2,1.1,[5.4,8.4],.65);}});
      grid('bm_top',w,5.4,cut-.4,1.9,.55,[12,14.6],.68);slab('plain',w,(cut+r)/2,Lo+.35,.12,(cut-r)/2,.12,.12,bm);
      // block east of the arch: sports shop, glass blocks, first-floor windows
      pic('bm_win',w,6.1,.7,5.9,7);pic('bm_win',w,9.2,1.3,5.9,7.1);pic('bm_win',w,12.1,1.3,5.9,7.1);pic('bm_win',w,14.7,.95,5.9,7.1);pic('bm_block',w,9.6,1.7,4.1,5.7);pic('bm_block',w,13,1.7,4.1,5.7);
      shop(w,7.6,11.2,3,5);shop(w,11.8,15.2,3,9);shop(w,4.4,7.1,3,3);text(w,11.4,3.55,.14,'היכל הספורט',.95,{w:900,font:92,color:'#f0bd2c',bg:'#17191b'});text(w,5.9,2.65,.12,'96',.42,{w:150,font:86,color:'#ffffff',bg:'#17613f'});
      // arch
      archAt(w,18.6,0,5.6,12.6,0,.75,'#e9dfcc',M.conc);archAt(w,18.6,0,4.2,11.6,.72,.06,'#6b6357',M.conc);slab('win',w,18.6,3.4,.8,1.75,3.3,.03,hx('#2b3136'));for(const y of[2.7,4.4,6.1])slab('plain',w,18.6,y,.85,1.75,.06,.03,hx('#8b7f6c'));const ap=w.P(18.6,0,.38);ph.box(ap[0],ap[2],2.8,.4,w.yaw,0,12);
      for(let s=22.6;s<53;s+=4.05){if(s<cut||s>cut){pic('bm_win',w,s,1.35,5,6.3);pic('bm_win',w,s,1.35,7.9,9.1)}shop(w,s-1.8,s+1.8,3.6,(s|0)%16);slab('sttw',w,s+2.02,1.9,.22,.2,1.9,.2,BS,1)}
      slab('sttw',w,52.6,7.2,.1,1.7,7.2,.5,BS,1);
      const k=W(tall)[3];text(k,k.l/2,4.9,.2,'K.S.P',.8,{w:420,font:100,color:'#f2b81f',bg:'#1c1a17'});const m=W(tall)[5];text(m,m.l/2,8.6,.25,'מזרחי טפחות',.62,{w:640,font:86,color:'#4a4542'});const ea=W(tall)[tall.length-1];if(ea)for(let i=0;i<4;i++)pic('bm_sq',ea,ea.l-3-i*2.2,.5,5.7,6.7);
    }}
  { // Residential tower on the corner: cream stone, framed windows, shops below, curved balconies in the notch
    const b=F('tower');if(b){const H=31.4,p=b.p;body(p,H);palms(W(p)[3],1,11,5,6);palms(W(p)[5],1,10,0);W(p).forEach((v,i)=>{face('sttw',v,0,v.l,0,H,TS,1);cap(v,H,hx('#e6d6c2'),.5);slab('plain',v,v.l/2,4.35,.05,v.l/2,.09,.06,hx('#c9a96c'));
        const n=Math.max(1,Math.round(v.l/3.3)),st=v.l/n;for(let j=0;j<n;j++){const s=(j+.5)*st;for(let f=0;f<8;f++)pic(f==1?'vent':'tw_win',v,s,f==1?.65:1.05,f==1?9.1:5+f*3.15,f==1?9.8:7.35+f*3.15,.05,TS);if(v.l>5&&i!=0&&i!=7&&st>2.4)if(i==3&&j<2)pic('tw_shop',v,s,Math.min(2.05,st*.49),0,4.25,.06,[.95,.9,.85]);else shop(v,s-st*.36,s+st*.36,3.4,(i*3+j*5)%16)}});
      for(const[x,z]of[p[5]]){for(let f=0;f<8;f++){const y=5+f*3.15;solid(at(paint(new THREE.CylinderGeometry(2.7,2.7,1.15,28),'#dcb294'),x,y,z),M.conc);ph.box(x,z,1.9,1.9,W(p)[3].yaw,y-.57,y+.57)}solid(at(paint(new THREE.CylinderGeometry(1.7,1.7,H-4,24),'#cfae96'),x,4+(H-4)/2,z),M.conc)}
      // roof terraces with open stone frames
      for(const i of[3,6,0]){const v=W(p)[i];for(const s of[.4,v.l/2,v.l-.4])slab('plain',v,s,H+2,-.5,.28,1.5,.28,hx('#eadfce'));slab('plain',v,v.l/2,H+3.6,-.5,v.l/2,.22,.3,hx('#eadfce'))}}}
  { // Ahuza 97: white two-storey corner with a deep white canopy and dark glass below
    const b=F('w97');if(b){const p=b.p,H=8;body(p,H);palms(W(p)[3],1,15,0);W(p).forEach((v,i)=>{face('plain',v,0,v.l,0,H,wh,.3);cap(v,H,wh,.1);const st=i==3||i==2||i==0;if(st){slab('win',v,v.l/2,1.6,.03,v.l/2-.25,1.5,.03,hx('#1f262b'));for(let s=3;s<v.l-1;s+=3.2)slab('prop',v,s,1.6,.07,.03,1.5,.03,hx('#787d80'));slab('plain',v,v.l/2,3.75,.5,v.l/2+(i==3?.95:0),.55,.5,wh)}
        if(i==3){pic('wh_sq',v,3.9,.75,5.1,6.6);for(const s of[7.6,12.6])pic('wh_win',v,s,1.75,4.45,7.1)}else if(v.l>10)for(let s=4;s<v.l-2;s+=5)pic('wh_sq',v,s,.75,5.1,6.6)});const w=W(p)[3];text(w,1.1,2.4,.12,'97',.42,{w:150,font:86,color:'#ffffff',bg:'#17613f'});names(b,W(p),3.32,.8,1.04)}}
  { // Ahuza 95: weathered concrete, shuttered gallery with an iron balcony, yellow shop sign
    const b=F('n95');if(b){const p=b.p,H=9.2,co=hx('#b5a590');body(p,H);W(p).forEach((v,i)=>{face('plain',v,0,v.l,0,H,co,.3);cap(v,H,hx('#a39482'),.35);if(i==3){const n=7,st=v.l/n;for(let j=0;j<n;j++){pic('shut',v,(j+.5)*st,st*.485,4.75,8.1,.06);shop(v,j*st+.1,(j+1)*st-.1,3.1,(j*5+2)%16)}slab('plain',v,v.l/2,4.5,.55,v.l/2,.14,.55,hx('#9d8c79'));slab('prop',v,v.l/2,5.5,1.05,v.l/2,.03,.03,dark);for(let s=.1;s<v.l;s+=.32)slab('prop',v,s,5.05,1.05,.012,.45,.012,dark);
          pic('yellow',v,2.6,1.9,3.1,4.3,.16);for(const[s,c]of[[11.5,'#c9702c'],[20.7,'#2f63a8'],[29.8,'#8c2f2a']]){const a=v.P(s,3.25,.8);B(a[0],a[2],'plain').box(...a,2.1,.05,.8,v.yaw,hx(c))}}else for(let s=2.5;s<v.l-1.5;s+=4)pic('wh_sq',v,s,.75,5,6.5)});names(b,W(p),3.2,.8,.2)}}
  { // Ahuza 87-89: low row of small shops with big signs above the awnings
    const b=F('row');if(b){const p=b.p,H=4.1;body(p,H);const w=W(p)[3];palms(w,1,41,0);W(p).forEach((v,i)=>{face('plain',v,0,v.l,0,H,hx('#d6cdbf'),.3);if(i!=3)cap(v,H,hx('#c4baa9'))});
      const board=(s,hw,y,hh,c)=>slab('plain',w,s,y,.55,hw,hh,.1,hx(c)),aw=(s,hw,c)=>{const a=w.P(s,3,.95);B(a[0],a[2],'plain').box(...a,hw,.06,.95,w.yaw,hx(c));slab('plain',w,s,2.86,1.9,hw,.16,.02,hx(c))};let i=0;for(const[s0,s1]of[[.3,4.6],[4.8,8.8],[9,14.8],[15,18.6],[18.8,21.8],[22,24.6],[25,29.5],[29.8,33],[33.3,40.6]])shop(w,s0,s1,2.9,(i++*7+4)%16);
      board(11.9,2.95,4.55,1.05,'#3c4048');pic('red',w,11.9,2.9,3.55,5.55,.67);slab('plain',w,11.9,3.1,1,2.9,.28,.95,hx('#33363c'));text(w,11.9,3.12,1.97,'stop at RED',.5,{w:760,font:88,color:'#e0483e'});
      board(16.8,1.85,4.35,.85,'#24408c');pic('guy',w,16.8,1.8,3.55,5.15,.67);aw(16.8,1.75,'#22252b');board(20.3,1.55,4.25,.85,'#3a3d44');pic('anise',w,20.3,1.5,3.45,5.05,.67);aw(20.3,1.5,'#2456a6');
      board(37,3.7,4.5,.8,'#f3efe9');text(w,37,4.5,.7,'כיפה אדומה',1.35,{w:660,font:104,color:'#a8202a'});aw(37,3.6,'#b5483f');text(w,37,2.86,1.94,'כיפה אדומה   כיפה אדומה   כיפה אדומה',.3,{w:2400,font:92,color:'#a8202a',bg:'#f1ece2'});text(w,32,2.4,.12,'87',.42,{w:150,font:86,color:'#ffffff',bg:'#17613f'});aw(27.2,2.2,'#4c4440');names(b,W(p),3.2,.8,.7,/כיפה אדומה/)}}
  { // Kiosks beside Beit Mishorim
    const b=F('kiosk');if(b){const p=b.p,H=3.7;body(p,H);palms(W(p)[2],2,13,7);W(p).forEach((v,i)=>{face('plain',v,0,v.l,0,H,hx('#cfcabf'),.3);cap(v,H,hx('#b9b3a6'),.08);if(i==2){shop(v,.2,3.4,2.8,7);shop(v,3.6,8,2.8,2);shop(v,8.4,14.2,2.8,11);pic('nekuda',v,5.8,2.4,3.1,4.3,.62);slab('plain',v,5.8,3.7,.5,2.45,.65,.1,hx('#e0b91e'));text(v,11.2,3.75,.5,'THE CORNER',1.25,{w:620,font:84,color:'#3f4347',bg:'#d3d2ce'});for(const[s,h,c]of[[5.8,2.4,'#27549c'],[1.8,1.6,'#e9e1cc'],[11.2,2.8,'#e6e6e2']]){const a=v.P(s,2.92,.9);B(a[0],a[2],'plain').box(...a,h,.05,.9,v.yaw,hx(c))}}})}}
  facades2({D,B,M,ph,blds,wall,face,slab,flat,win,text,solid,at,hx,put,keep,roadAt,F,W,body,shop,cap,names});
}
