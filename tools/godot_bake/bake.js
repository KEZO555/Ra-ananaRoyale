// Runs inside the served browser game and writes everything the Godot project needs to godot/bake (then godot/tools/build.gd makes scenes of it).
//   const b=await import('/tools/godot_bake/bake.js'); await b.all()
import * as THREE from 'three';
import {H,slope} from '/src/terrain.js';
import {gunGeo,GUNS,gunMat} from '/src/weapons.js';
import {chuteGeo} from '/src/actors.js';
import {Builder} from '/src/kit.js';
const G=window.G,W=G.W,M=W.M;
const post=async(p,b)=>{const r=await fetch('/bake/'+p,{method:'POST',body:b});if(!r.ok)throw new Error(p)};
// one file: length of the header, header (JSON), then the arrays one after the other. Everything is float32
export class Pack{constructor(){this.h={};this.b=[];this.n=0}
  add(k,a){const f=a instanceof Float32Array?a:Float32Array.from(a);this.h[k]=[this.n,f.length];this.b.push(f);this.n+=f.length}
  async save(p,extra={}){let j=JSON.stringify({a:this.h,...extra});const e=new TextEncoder();let u=e.encode(j);const pad=(4-u.length%4)%4;u=e.encode(j+' '.repeat(pad));await post(p,new Blob([new Uint32Array([u.length]),u,...this.b]))}}
// Godot's rules: triangles turn the other way, pictures start at the top. Colours are linear and kept as the root of colour / K, so that 8 bits are enough
const E=(v,K)=>Math.sqrt(Math.max(0,v)/K);
const surf=(P,k,p,n,u,c,y,K=1,flip=true)=>{const N=p.length/3,o=new Uint32Array(N);for(let i=0;i<N;i+=3){o[i]=i;o[i+1]=i+2;o[i+2]=i+1}const re=(a,z,w,f)=>{const r=new Float32Array(N*w);for(let i=0;i<N;i++)f(r,i*w,a,o[i]*z);return r},v3=(r,i,a,j)=>{r[i]=a[j];r[i+1]=a[j+1];r[i+2]=a[j+2]};
  P.add(k+'/p',re(p,3,3,v3));P.add(k+'/n',re(n,3,3,v3));if(u)P.add(k+'/u',re(u,2,2,(r,i,a,j)=>{r[i]=a[j];r[i+1]=flip?1-a[j+1]:a[j+1]}));if(c)P.add(k+'/c',re(c,3,4,(r,i,a,j)=>{r[i]=E(a[j],K);r[i+1]=E(a[j+1],K);r[i+2]=E(a[j+2],K);r[i+3]=1}));if(y)P.add(k+'/y',re(y,1,2,(r,i,a,j)=>{r[i]=a[j]}))};
// a builder: its triangles, lifted onto the hills, and its boxes as instances: 12 numbers of transform, colour + height above the ground, half sizes + picture scale
function builder(P,k,b){if(b.p.length){const g=b.geo(H),a=g.attributes;surf(P,'m/'+k,a.position.array,a.normal.array,a.uv.array,a.color.array,a.gy.array,4)}
  if(b.B.length){const o=new Float32Array(b.B.length*20);b.B.forEach(([x,y,z,hx,hy,hz,yaw,col,s],i)=>{const c=Math.cos(yaw),q=Math.sin(yaw),X=[c*hx,-q*hx],Z=[q*hz,c*hz],h=(a,d)=>H(x+a*X[0]+d*Z[0],z+a*X[1]+d*Z[1]),h0=h(-1,-1),h1=h(1,-1),h2=h(1,1),h3=h(-1,1);
      o.set([X[0],0,Z[0],x,(h1+h2-h0-h3)/4,hy,(h2+h3-h0-h1)/4,y+(h0+h1+h2+h3)/4,X[1],0,Z[1],z,E(col[0],4),E(col[1],4),E(col[2],4),y,hx,hy,hz,s],i*20)});P.add('b/'+k,o)}}
const o3=new THREE.Object3D(),up=new THREE.Vector3(0,1,0),nrm=new THREE.Vector3(),tq=new THREE.Quaternion(),col=new THREE.Color();
function scatter(P,scat){for(const[k,l]of Object.entries(scat)){const o=new Float32Array(l.length*16);l.forEach((e,i)=>{o3.position.set(e[0],e[1]+H(e[0],e[2]),e[2]);o3.rotation.set(0,e[3],0);if(W.TILT.test(k)){const[a,b]=slope(e[0],e[2]);o3.quaternion.premultiply(tq.setFromUnitVectors(up,nrm.set(-a,1,-b).normalize()))}o3.scale.setScalar(e[4]);o3.updateMatrix();const m=o3.matrix.elements,c=e[5]?(e[5].isColor?e[5]:col.set(e[5])):col.setRGB(1,1,1);o.set([m[0],m[4],m[8],m[12],m[1],m[5],m[9],m[13],m[2],m[6],m[10],m[14],E(c.r,1),E(c.g,1),E(c.b,1),1],i*16)});P.add('s/'+k,o)}}
// a solid shape: how many corners, bottom, top, kind (1 building, 2 building with a pitched roof), corners
const prism=(o,l)=>l.push(o.p.length,o.y0,o.y1,o.b?(o.hip?2:1):0,...o.p.flat());
export async function cells(from=0,to=1e9){window.__raw=true;const still=new Set();for(const l of W.ph.cells)if(l)for(const o of l)still.add(o);for(const c of W.on)for(const b of c.boxes||[])still.delete(b);
  const own=new Map();for(const o of still){const i=W.cell((o.x0+o.x1)/2,(o.z0+o.z1)/2);(own.get(i)||own.set(i,[]).get(i)).push(o)}
  let n=0;for(const c of W.C.slice(from,to)){const keep=[c.boxes,c.e];for(const _ of W.block(c));const P=new Pack();for(const[k,b]of c.raw.BS)builder(P,k,b);scatter(P,c.raw.scat);const a=[],b=[];for(const o of c.boxes)prism(o,a);for(const o of own.get(c.i)||[])o.b||o.y1-o.y0>8.5?prism(o,b):prism(o,a);P.add('solid',a);P.add('houses',b);for(const o of c.boxes)W.ph.remove(o);c.raw=null;[c.boxes,c.e]=keep;
    // the light copy for far away
    c.far.children.forEach(m=>{if(!m.isMesh)return;const g=m.geometry.attributes;surf(P,m===c.house?'f/house':'f/road',g.position.array,g.normal.array,g.uv?.array,g.color.array,null,1,false)});
    await P.save('cells/'+c.i+'.bin',{x:c.x,z:c.z});n++}window.__raw=false;return n}
// ---------- materials and pictures
const mats={},seen=new Map(),pics=new Map();
async function pic(t,name,q=.92){if(!t)return null;const im=t.image;if(pics.has(im))return pics.get(im);const src=im.currentSrc||im.src||'';if(src.includes('/assets/')){const f='pub:'+decodeURIComponent(src.split('/assets/')[1]);pics.set(im,f);return f}
  const w=im.width,h=im.height,c=document.createElement('canvas');c.width=w;c.height=h;c.getContext('2d').drawImage(im,0,0);const b=await new Promise(r=>c.toBlob(r,'image/webp',q));const f=name+'.webp';await post('pics/'+f,b);pics.set(im,f);return f}
const NM=new Map();for(const[k,m]of Object.entries(M))NM.set(m,k);
async function mat(m,hint){if(seen.has(m))return seen.get(m);let k=NM.get(m)||(m===gunMat?'gun':hint),i=1;while(mats[k])k=hint+'_'+i++;seen.set(m,k);
  mats[k]={color:m.color?[m.color.r,m.color.g,m.color.b]:[1,1,1],rough:m.roughness??1,metal:m.metalness??0,cut:m.alphaTest||0,two:m.side==2,trans:!!m.transparent,alpha:m.opacity,vc:!!m.vertexColors,map:await pic(m.map,k),normal:await pic(m.normalMap,k+'_n'),orm:await pic(m.roughnessMap,k+'_r'),emit:await pic(m.emissiveMap,k+'_e'),ei:m.emissiveIntensity,ec:m.emissive?[m.emissive.r,m.emissive.g,m.emissive.b]:[0,0,0],rep:m.map?[m.map.repeat.x,m.map.repeat.y]:[1,1],flipY:m.map?m.map.flipY:true};return k}
// a model: every piece of it with one material. World matrices are applied
const geo=async(P,i,g,m,hint,mx)=>{const q=(g.index?g.toNonIndexed():g.clone());if(mx)q.applyMatrix4(mx);const list=Array.isArray(m)?q.groups.map(e=>[e.start,e.count,m[e.materialIndex]]):[[0,q.attributes.position.count,m]];for(const[s,n,mm]of list){if(!mm)continue;const cut=(a,z)=>{if(!a)return null;const o=new Float32Array(n*z);for(let v=0;v<n;v++)for(let c=0;c<z;c++)o[v*z+c]=a.getComponent(s+v,c);return o},A=q.attributes;surf(P,'m/'+(i.n++)+':'+await mat(mm,hint),cut(A.position,3),cut(A.normal,3),cut(A.uv,2),mm.vertexColors?cut(A.color,3):null,null,1,mm.map?mm.map.flipY:true)}};
async function object(name,o){const P=new Pack(),i={n:0};o.updateMatrixWorld(true);const inv=o.matrixWorld.clone().invert(),l=[];o.traverse(m=>{if(m.isMesh)l.push(m)});for(const m of l)await geo(P,i,m.geometry,m.material,name,inv.clone().multiply(m.matrixWorld));await P.save('models/'+name+'.bin')}
export async function models(){
  for(const[k,l]of Object.entries(W.parts)){for(const[suf,L]of[['',l],['_low',W.LOW[k]]]){if(!L)continue;const P=new Pack(),i={n:0},tint=[];for(const[g,m,t]of L){tint.push(t||0);await geo(P,i,g,m,k)}await P.save('models/'+k+suf+'.bin',{tint})}}
  const guns={};for(const k of Object.keys(GUNS)){const e=gunGeo(k);for(const[s,g,m]of[['body',e.body,e.bm],['mag',e.mag,e.mm]]){const P=new Pack();await geo(P,{n:0},g,m,'gun_'+k);await P.save(`models/gun_${k}_${s}.bin`)}guns[k]={mz:e.mz,lh:e.lh}}
  for(const[k,g]of[['supp',G.vm.supp.geometry],['grip',G.vm.grip.geometry]]){const P=new Pack();await geo(P,{n:0},g,gunMat,k);await P.save('models/x_'+k+'.bin')}
  {const P=new Pack(),o=new THREE.Mesh(chuteGeo,new THREE.MeshStandardMaterial({vertexColors:true,side:2,roughness:.8}));await geo(P,{n:0},o.geometry,o.material,'chute');await P.save('models/chute.bin')}
  for(const k of['ammo','med','plate','nade','chest','bench','ride'])await object('p_'+k,G.MAKE[k]());const cr=G.MAKE.supply();cr.remove(cr.getObjectByName('chute'));await object('p_supply',cr);
  const pl=G.plane.clone(true);const props=[];for(const c of[...pl.children])if(c.userData.p){props.push(c.position.toArray());pl.remove(c)}pl.position.set(0,0,0);pl.rotation.set(0,0,0);await object('plane',pl);
  await pic(G.vm.fl.material.map,'flash');await post('models.json',JSON.stringify({guns,props}));return Object.keys(mats).length}
export async function fixed(){const P=new Pack();for(const[k,b]of W.fixed)builder(P,k,b);scatter(P,W.fixedScat);await P.save('fixed.bin');const Q=new Pack(),i={n:0};let n=0;for(const m of W.loose.children){m.updateMatrixWorld(true);await geo(Q,i,m.geometry,m.material,'lm',m.matrixWorld);n++}await Q.save('loose.bin');return n}
export async function pictures(){for(const[k,m]of Object.entries(M))await mat(m,k);for(const k of['name0','name1','name2','num','sign0','sign1','sign2','sign3'])await mat(W.mat(k),k);
  const c=document.createElement('canvas');c.width=W.MW;c.height=W.MH;const g=c.getContext('2d'),d=g.createImageData(W.MW,W.MH);for(let i=0;i<W.m1.length;i++){d.data[i*4]=d.data[i*4+1]=d.data[i*4+2]=W.m1[i];d.data[i*4+3]=255}g.putImageData(d,0,0);await post('pics/ground_mask.png',await new Promise(r=>c.toBlob(r,'image/png')));
  await post('pics/map_big.webp',await new Promise(r=>W.map.big.toBlob(r,'image/webp',.93)));return Object.keys(mats).length}
export async function meta(){const ix=new Map();W.nodes.forEach((n,i)=>ix.set(n,i));const e=[];W.nodes.forEach((n,i)=>{for(const w of n.e)if(w>i)e.push(i,w)});const D=W.D,r2=v=>Math.round(v*100)/100;
  const blds=W.blds.map(b=>({p:b.p.map(q=>q.map(r2)),H:r2(b.H)}));
  await post('meta.json',JSON.stringify({nodes:W.nodes.flatMap(n=>[r2(n.x),r2(n.z)]),edges:e,main:W.main,spots:W.spots.flatMap(s=>[r2(s.x),r2(s.z)]),stops:G.stops,frame:D.frame,grid:D.grid,lim:W.lim,mask:[W.MW,W.MH],hoods:D.hoods,hoodN:D.hoodN,hoodGrid:D.hoodGrid,lines:D.lines,blds,roads:D.r.map(r=>({p:r.p,n:r.n,w:r.w,sw:r.sw,big:+r.big,m:+r.m,fast:+r.fast})),areas:D.a.map(a=>({p:a.p,k:a.k})),centers:D.b.map(b=>[r2(b.cx),r2(b.cz)])}));
  await post('materials.json',JSON.stringify(mats,null,1));return[W.nodes.length,e.length/2,blds.length]}
export async function all(){const l=[];for(const[k,f]of Object.entries({fixed,models,pictures,meta,cells}))l.push([k,await f()]);return l}
// the simple trees that stand for the real ones far away
export async function farTrees(){for(const k of[0,1,2,3]){for(const c of W.C){const m=c.trees.children.find(m=>c.t.some(t=>t[0]==k||k==2&&t[0]==5)&&m.instanceMatrix.count==c.t.filter(t=>t[0]==k||k==2&&t[0]==5).length&&farKind(c,m)==k);if(!m)continue;const P=new Pack();surf(P,'m/0:car0',m.geometry.attributes.position.array,m.geometry.attributes.normal.array,null,m.geometry.attributes.color.array);await P.save('models/far_t'+k+'.bin',{tint:[1]});break}}return 1}
const farKind=(c,m)=>[0,1,2,3].filter(k=>c.t.some(t=>t[0]==k||k==2&&t[0]==5))[c.trees.children.indexOf(m)];
