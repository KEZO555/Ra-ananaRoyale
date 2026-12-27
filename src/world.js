// The whole city. Far away it is a light copy (far.js); within reach of the camera each block of 180 m is built in full, a few milliseconds per frame, and removed again when left behind.
import * as THREE from 'three';
import {rng,inPoly,polyDist,segDist,clamp,lerp} from './util.js';
import * as T from './textures.js';
import {Physics} from './physics.js';
import {H,slope,loadHeights,bounds} from './terrain.js';
import {REAL} from './models.js';
import {thin,Near,simplifierReady} from './lod.js';
import {landmarks,LMH} from './landmarks.js';
import {FACADES} from './facades.js';
import {signStyle} from './names.js';
import {Builder,paint,merge,hexc,at,carParts,treeParts} from './kit.js';
import {farCity} from './far.js';
import {cityMap} from './map.js';
import {roadNet} from './nav.js';
import {makeGrass} from './grass.js';
const V=THREE.Vector3;export const CELL=180;
const REACH={low:60,med:110,high:240};   // full detail begins this far from the camera, metres
export async function buildWorld(scene,q,progress){
  const tick=async(s,p)=>{progress(s,p);await new Promise(r=>setTimeout(r,20))};await tick('מוריד את המפה',.05);
  const D=await(await fetch('./city.json')).json();await loadHeights(D.grid);const TB=new Int16Array(await(await fetch('./trees.bin')).arrayBuffer());
  const G=bounds(),NCX=(G.x1-G.x0)/CELL,NCZ=(G.z1-G.z0)/CELL,[CX,CZ,HX,HZ]=D.frame,lim={x0:CX-HX+5,x1:CX+HX-5,z0:CZ-HZ+5,z1:CZ+HZ-5},ph=new Physics(G,lim);
  const cellOf=(x,z)=>clamp(Math.floor((z-G.z0)/CELL),0,NCZ-1)*NCX+clamp(Math.floor((x-G.x0)/CELL),0,NCX-1);
  const C=Array.from({length:NCX*NCZ},(_,i)=>({i,x:G.x0+(i%NCX+.5)*CELL,z:G.z0+((i/NCX|0)+.5)*CELL,b:[],r:[],a:[],t:[],pre:[],state:0}));
  await tick('מייצר חומרים',.12);const X=T.groundTextures(),Q=await T.scans();await tick('מצייר חזיתות',.3);
  const F=[T.facade(11,0),T.facade(12,0),T.facade(13,2),T.facade(14,0)],S=T.shopfronts();await tick('מקים את רעננה',.45);
  const std=(t,o={})=>new THREE.MeshStandardMaterial({...t,vertexColors:true,...o});
  // break up tiling and add grime with world-space noise
  const grime=(m,k,det,sc)=>{m.onBeforeCompile=s=>{if(det){s.uniforms.dC={value:det.map};s.uniforms.dN={value:det.normalMap};s.uniforms.dS={value:new THREE.Vector2(sc[0],sc[1])};s.uniforms.dW={value:sc[2]??.45}}s.vertexShader=s.vertexShader.replace('#include <common>','#include <common>\nattribute float gy;varying float vGY;varying vec3 vWP;').replace('#include <fog_vertex>','#include <fog_vertex>\nvGY=gy==0.?99.:gy-1.;vWP=(modelMatrix*vec4(transformed,1.)).xyz;');
    s.fragmentShader=s.fragmentShader.replace('#include <common>',`#include <common>
varying vec3 vWP;varying float vGY;${det?'uniform sampler2D dC,dN;uniform vec2 dS;uniform float dW;float dK;':''}float h2(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}float n2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+1.),f.x),f.y);}`).replace('#include <color_fragment>',`#include <color_fragment>
${k==='wall'?'float a=vWP.x+vWP.z;float g=n2(vec2(a*.23,vWP.y*.11))*.75+n2(vec2(a*1.1,vWP.y*.35))*.25;diffuseColor.rgb*=mix(.88,1.05,g);diffuseColor.rgb*=mix(vec3(.66,.63,.58),vec3(1.),smoothstep(-.1,1.5+g,vGY));':'float g=n2(vWP.xz*.09)*.6+n2(vWP.xz*.5)*.4;diffuseColor.rgb*=mix(.78,1.14,g);'}${det?'dK=smoothstep(.68,.76,texture2D(roughnessMap,vRoughnessMapUv).g);vec3 dA=texture2D(dC,vMapUv*dS).rgb/max(textureLod(dC,vMapUv*dS,11.).rgb,vec3(.05));diffuseColor.rgb*=mix(vec3(1.),dA,dK*dW);':''}`);if(det)s.fragmentShader=s.fragmentShader.replace('#include <normal_fragment_maps>',THREE.ShaderChunk.normal_fragment_maps.replace('mapN.xy *= normalScale;','mapN.xy *= normalScale;mapN.xy+=(texture2D(dN,vMapUv*dS).xy*2.-1.)*dK*1.1;'))};m.customProgramCacheKey=()=>'grime'+k+!!det;return m};
  const ns=(x)=>new THREE.Vector2(x,x);
  const pt=(n,u=0,v=0)=>{const x=new THREE.TextureLoader().load(`./assets/raanana/${n}.webp`);x.colorSpace=THREE.SRGBColorSpace;x.anisotropy=8;if(u){x.wrapS=x.wrapT=THREE.MirroredRepeatWrapping;x.repeat.set(u,v)}return x};
  const M={f0:grime(std(F[0],{metalness:1,envMapIntensity:1.1}),'wall',Q.plaster2,[6,5.6]),f1:grime(std(F[1],{metalness:1,envMapIntensity:1.1}),'wall',Q.stone,[5,4.6,.8]),f2:grime(std(F[2],{metalness:1,envMapIntensity:1.2}),'wall',Q.plaster,[6,5.6]),f3:grime(std(F[3],{metalness:1,envMapIntensity:1.1}),'wall',Q.plaster2,[6,5.6]),
    plain:grime(std(X.plaster),'wall',Q.plaster2,[1.35,1.35,.6]),shop:std(S,{metalness:1,emissive:0xffffff,emissiveIntensity:.9}),roof:grime(std(Q.roof),'g'),tiles:grime(std(Q.tiles),'g'),stone:grime(std(Q.gardenwall),'g'),
    soil:std(Q.grass,{color:0xb9a58c}),pic:std({map:pt('atlas')},{roughness:.7}),pic2:std({map:pt('atlas2')},{roughness:.7}),band:std({map:pt('band',1/9,1/1.9)},{roughness:.85}),sttw:std({map:pt('stone_tw',1/6.8,1/1.6)},{roughness:.85}),brick:std(T.brick(),{roughness:.85}),clad:std(T.ashlar(),{roughness:.8}),conc:grime(std({map:X.plaster.map},{roughness:.9}),'wall'),win:new THREE.MeshStandardMaterial({vertexColors:true,roughness:.08,metalness:.75,envMapIntensity:1.2}),
    glass:new THREE.MeshStandardMaterial({color:0x8fb0b5,roughness:.06,metalness:.4,transparent:true,opacity:.38,depthWrite:false}),
    walk:grime(std(Q.paver),'g'),road:grime(std(Q.asphalt),'g'),mark:std({map:X.plaster.map},{roughness:.7}),prop:new THREE.MeshStandardMaterial({vertexColors:true,roughness:.55,metalness:.25})};
  ['walk','curb','road','mark'].forEach((k,i)=>{if(k=='curb')M.curb=std({map:X.plaster.map},{roughness:.8});const m=M[k];m.polygonOffset=true;m.polygonOffsetFactor=-(i+2);m.polygonOffsetUnits=-(i+1)*30;m.depthWrite=false});M.court=M.curb;
  // ---------- roads: lookup by place
  const RG=new Map(),rk=(x,z)=>Math.floor(x/30)*1000+Math.floor(z/30);D.r.forEach((r,ri)=>{r.i=ri;r.n??='';r.o??=0;r.fast=['motorway','trunk'].includes(r.k);r.big=r.fast||['primary','secondary','tertiary','residential','living_street','unclassified'].includes(r.k);r.m=['primary','secondary','tertiary'].includes(r.k);r.sw=r.fast?.5:r.big?(r.m?3.2:2.3):0;for(let i=1;i<r.p.length;i++){const[a,b]=[r.p[i-1],r.p[i]],s={a,b,r};for(let x=Math.floor((Math.min(a[0],b[0])-14)/30);x<=Math.floor((Math.max(a[0],b[0])+14)/30);x++)for(let z=Math.floor((Math.min(a[1],b[1])-14)/30);z<=Math.floor((Math.max(a[1],b[1])+14)/30);z++){const k=x*1000+z;(RG.get(k)||RG.set(k,[]).get(k)).push(s)}}});
  const roadAt=(x,z)=>{let m=99,o=null;for(const s of RG.get(rk(x,z))||[]){const d=segDist(x,z,...s.a,...s.b)-s.r.w/2;if(d<m){m=d;o=s.r}}return{d:m,r:o}};
  const nh=new Map();const jn=(x,z)=>nh.get(Math.floor(x/40)*1000+Math.floor(z/40));   // junctions
  {const seen=new Map();for(const r of D.r)if(r.big)for(const q of r.p){const k=q[0].toFixed(1)+','+q[1].toFixed(1);seen.set(k,(seen.get(k)||0)+(q===r.p[0]||q===r.p.at(-1)?1:2))}
    for(const[k,n]of seen)if(n>2){const[x,z]=k.split(',').map(Number),c=Math.floor(x/40)*1000+Math.floor(z/40);(nh.get(c)||nh.set(c,[]).get(c)).push([x,z])}}
  const nearJ=(x,z)=>{let m=99;for(let i=-1;i<2;i++)for(let j=-1;j<2;j++)for(const q of jn(x+i*40,z+j*40)||[]){const d=Math.abs(q[0]-x)+Math.abs(q[1]-z);if(d<m)m=d}return m};
  // roads cut into pieces of at most 10 m, so that they lie on the hills
  for(const r of D.r){const p=[r.p[0]];for(let i=1;i<r.p.length;i++){const a=r.p[i-1],b=r.p[i],n=Math.max(1,Math.ceil(Math.hypot(b[0]-a[0],b[1]-a[1])/10));for(let k=1;k<=n;k++)p.push([lerp(a[0],b[0],k/n),lerp(a[1],b[1],k/n)])}r.q=p;for(const i of new Set(p.map(e=>cellOf(...e))))C[i].r.push(r)}
  // ---------- buildings: shapes for walking and shooting are there for the whole city at once
  const blds=[],keep=[],items=[],index=new Map(),nums=[...new Set(D.b.map(b=>b.h).filter(Boolean))].slice(0,256);
  const itemOf=q=>{const k=q.n+q.bg;let i=index.get(k);if(i==null){i=items.push(q)-1;index.set(k,i)}return i};
  const inB=(x,z,m=0)=>{for(const o of ph.near(x,z))if(o.b&&(inPoly(o.p,x,z)||m&&polyDist(o.p,x,z)<m))return o;return null};
  for(const b of D.b){b.x0=Math.min(...b.p.map(q=>q[0]));b.x1=Math.max(...b.p.map(q=>q[0]));b.z0=Math.min(...b.p.map(q=>q[1]));b.z1=Math.max(...b.p.map(q=>q[1]));b.cx=b.p.reduce((s,q)=>s+q[0],0)/b.p.length;b.cz=b.p.reduce((s,q)=>s+q[1],0)/b.p.length;b.o=ph.add(b.p,0,3,{b:1})}
  const edges=b=>b.E||(b.E=b.p.map((a,i)=>{const c=b.p[(i+1)%b.p.length],l=Math.hypot(c[0]-a[0],c[1]-a[1])||1,ux=(c[0]-a[0])/l,uz=(c[1]-a[1])/l,mx=(a[0]+c[0])/2+uz*3.5,mz=(a[1]+c[1])/2-ux*3.5;const rd=roadAt(mx,mz);return{i,a,l,ux,uz,rd:rd.d,rn:rd.r?.n||'',open:!inB(mx,mz)}}));
  for(const[k,x,z]of FACADES){const b=D.b.find(b=>!b.k&&inPoly(b.p,x,z));if(b)b.f=k}
  // every real business goes to the street-facing wall closest to its mapped position
  for(const q of D.poi){let m=24,o=null;for(const b of D.b){if(b.k||q.x<b.x0-20||q.x>b.x1+20||q.z<b.z0-20||q.z>b.z1+20||b.a<25)continue;for(const e of edges(b)){if(e.l<2.6)continue;const s=clamp((q.x-e.a[0])*e.ux+(q.z-e.a[1])*e.uz,0,e.l),d=Math.hypot(e.a[0]+e.ux*s-q.x,e.a[1]+e.uz*s-q.z)+(e.open?0:14)+Math.max(0,e.rd-9)*.5;if(d<m){m=d;o={b,e,s}}}}if(o){((o.b.S||(o.b.S={}))[o.e.i]||(o.b.S[o.e.i]=[])).push([o.s,q])}}
  // the wall that carries the name and number, and the way in: open, near the street of its address
  for(const b of D.b)if(!b.k){let m=1e9;for(const e of edges(b)){if(e.l<1.6)continue;const d=e.rd+(e.open?0:25)+(b.st&&e.rn==b.st?-14:0)-Math.min(e.l,10)*.4;if(d<m){m=d;b.F=e.i}}}
  const walls=['#fff6e6','#f6e7cc','#ecd6b2','#f7efe0','#e9dcc6','#fffaf0','#e6cba4','#e4ded2'].map(hexc);
  // what kind of building: the same answers every time, because the dice are seeded with the building's number
  const spec=(b,r)=>{const p=b.p,n=p.length;if(b.near==null){b.near=99;for(const q of p)b.near=Math.min(b.near,(o=>o.r&&o.r.m?o.d:99)(roadAt(...q)))}
    const pub=['school','public','civic','townhall','commercial','retail','office','industrial','warehouse'].includes(b.t),biz=!!b.S,shed=['roof','shed','garage','garages','carport','hut'].includes(b.t),shop=!shed&&(biz||!['school','detached','house','industrial','warehouse'].includes(b.t)&&!['place_of_worship','townhall','kindergarten'].includes(b.c)&&b.near<13&&b.a>120),house=!pub&&b.t!='apartments'&&b.a<285&&!shop&&!(b.l>2);
    const L=shed?1:b.l||(house?(b.a<60?1:1+(r()<.72)):pub?2+(r()*2|0):b.a>1200?3:3+(r()*4|0)+(shop&&r()<.4?1:0)),quad=n===4,hip=house&&!shed&&quad&&b.a>50&&r()<.8,g0=shop?4:3.1,H=shed?2.6:g0+(L-1)*3.1;
    return{pub,biz,shed,shop,house,L,hip,g0,H,par:hip?0:shed?.15:.95,col:walls[r()*walls.length|0],kind:pub?'f2':b.t=='apartments'&&r()<.45?'f1':r()<.5?'f0':'f3'}};
  D.b.forEach((b,bi)=>{b.i=bi;b.h??='';if(b.k){b.o.y1=LMH[b.k];blds.push({p:b.p,H:LMH[b.k],cx:b.cx,cz:b.cz,k:b.k});return}if(b.f){ph.remove(b.o);return}
    const s=b.spec=spec(b,rng(bi*7919+3));b.o.y1=s.H;if(s.hip)b.o.hip=.42;blds.push({p:b.p,H:s.H,cx:b.cx,cz:b.cz,n:b.n,hip:s.hip});C[cellOf(b.cx,b.cz)].b.push(b)});
  // ---------- signs: sheets drawn when the first sign on them is needed
  const nameP=T.NA.max,nameQuadIn=B=>(A,B_,n,y0,y1,q)=>{const i=itemOf(q),pg=i/nameP|0,j=i%nameP,{cols,W,H,cw,ch}=T.NA,u=(j%cols)*cw/W,v=1-(j/cols|0)*ch/H;B('name'+pg).quad([A[0],y0,A[1]],[B_[0],y0,B_[1]],[B_[0],y1,B_[1]],[A[0],y1,A[1]],n,u,u+cw/W,v-ch/H,v,[1,1,1])};
  const names=[...new Set(D.r.map(r=>r.n).filter(Boolean))],nameIdx=new Map(names.map((n,i)=>[n,i])),lazy=new Map();
  const mat=k=>{if(M[k])return M[k];if(lazy.has(k))return lazy.get(k);let m;const pg=+k.slice(-1),s=pg?.5:q=='low'?.5:1;
    if(k.startsWith('name')){const t=T.nameAtlas(items.slice(pg*nameP,(pg+1)*nameP),s);m=new THREE.MeshStandardMaterial({map:t,roughness:.5,emissive:0xffffff,emissiveMap:t,emissiveIntensity:.1})}
    else if(k=='num'){const t=T.numberAtlas(nums);m=new THREE.MeshStandardMaterial({map:t,roughness:.5,emissive:0xffffff,emissiveMap:t,emissiveIntensity:.12})}
    else m=new THREE.MeshStandardMaterial({map:T.signAtlas(names.slice(pg*128,pg*128+128),D.en,s),color:0xa3a39e,alphaTest:.5,roughness:.75,envMapIntensity:.5});lazy.set(k,m);return m};
  // builders and props -> meshes on the hills; yields between pieces
  const order={walk:1,curb:2,court:2,road:3,mark:4},o3=new THREE.Object3D(),up=new V(0,1,0),nrm=new V(),tilt=new THREE.Quaternion(),TILT=/^(car|ccar|rail|barrier|bench)/;
  function emit(BS,scat){const g=new THREE.Group(),st=[],nr=[];
    return{g,st,near:nr,*run(){for(const[k,b]of BS){if(!b.p.length)continue;const m=new THREE.Mesh(b.geo(H),mat(k));m.geometry.computeBoundingSphere();m.receiveShadow=true;if(order[k])m.renderOrder=order[k];else if(k!='glass'&&!/^(name|num|sign)/.test(k))st.push(m);m.matrixAutoUpdate=false;g.add(m);yield}
      for(const[k,l]of Object.entries(scat)){const lod=!!LOW[k],its=[];for(const[geo,mt,tint]of LOW[k]||parts[k]){const m=new THREE.InstancedMesh(geo,mt,l.length);l.forEach((e,i)=>{let it=its[i];if(!it){o3.position.set(e[0],e[1]+H(e[0],e[2]),e[2]);o3.rotation.set(0,e[3],0);if(TILT.test(k)){const[a,b]=slope(e[0],e[2]);o3.quaternion.premultiply(tilt.setFromUnitVectors(up,nrm.set(-a,1,-b).normalize()))}o3.scale.setScalar(e[4]);o3.updateMatrix();it=its[i]={x:e[0],z:e[2],m:o3.matrix.clone(),color:e[5]&&!e[5].isColor?new THREE.Color(e[5]):e[5],slots:[]}}m.setMatrixAt(i,it.m);if(lod)it.slots.push([m,i]);if(tint&&it.color)m.setColorAt(i,it.color)});m.receiveShadow=true;m.matrixAutoUpdate=false;m.computeBoundingSphere();st.push(m);g.add(m)}if(lod){near.add(k,its);nr.push([k,its])}yield}}}}
  // ---------- props
  const leafM=(t)=>{const m=new THREE.MeshStandardMaterial({map:t,alphaTest:.4,side:THREE.DoubleSide,vertexColors:true,roughness:.85,envMapIntensity:.45});m.alphaToCoverage=true;m.onBeforeCompile=s=>{s.uniforms.time=wind;s.vertexShader=s.vertexShader.replace('#include <common>','#include <common>\nuniform float time;').replace('#include <begin_vertex>','#include <begin_vertex>\n#ifdef USE_INSTANCING\nfloat ph=instanceMatrix[3].x*.3+instanceMatrix[3].z*.2;transformed+=vec3(sin(time*1.3+ph+position.y),sin(time*2.1+position.x*2.+ph)*.4,cos(time*1.1+ph+position.x))*.018*position.y;\n#endif');
      s.fragmentShader=s.fragmentShader.replace('#include <normal_fragment_begin>','#include <normal_fragment_begin>\nnormal=normalize(vNormal);nonPerturbedNormal=normal;').replace('#include <opaque_fragment>','outgoingLight+=diffuseColor.rgb*vec3(.32,.36,.1)*.55;\n#include <opaque_fragment>')};return m};
  const wind={value:0},LM=leafM(T.leafCard('leaf')),PM=leafM(T.leafCard('palm')),barkM=t=>new THREE.MeshStandardMaterial({...t,vertexColors:true}),bark=barkM(Q.bark),palmB=barkM(Q.palm);
  const carM=new THREE.MeshPhysicalMaterial({vertexColors:true,roughness:.42,metalness:.25,clearcoat:1,clearcoatRoughness:.06}),carG=new THREE.MeshStandardMaterial({color:0x10161a,roughness:.05,metalness:.75,envMapIntensity:1.3});
  const tp=treeParts();const parts={};tp.forEach((t,i)=>parts['t'+i]=[...(t.trunk?[[t.trunk,t.palm?palmB:bark,0]]:[]),[t.leaf,t.palm?PM:LM,1]]);
  for(let k=0;k<3;k++){const c=carParts(k);parts['car'+k]=[[c.body,carM,1],[c.glass,carG,0],[c.det,M.prop,0]]}
  const cyl=(a,b,h,c,...t)=>paint(at(new THREE.CylinderGeometry(a,b,h,12),...t),c),bx=(x,y,z,c,...t)=>paint(at(new THREE.BoxGeometry(x,y,z),...t),c);
  parts.solar=[[merge([cyl(.27,.27,1.25,'#e8e9e8',0,1.25,-.45,0,0,Math.PI/2),bx(1.05,.07,1.7,'#10203a',0,.62,.35,.72),bx(1.12,.05,1.78,'#a9adb0',0,.59,.35,.72),bx(.05,1.05,.05,'#8b8f92',-.45,.52,-.45),bx(.05,1.05,.05,'#8b8f92',.45,.52,-.45)]),M.prop,0]];
  parts.ac=[[merge([bx(.85,.6,.32,'#dcdcd6',0,0,0),cyl(.23,.23,.02,'#3a3c3d',-.1,0,.165,Math.PI/2)]),M.prop,0]];
  parts.lamp=[[merge([cyl(.05,.09,6.4,'#5a6064',0,3.2,0),bx(1.5,.06,.06,'#5a6064',.7,6.35,0),bx(.62,.07,.24,'#cfd3d4',1.5,6.33,0),cyl(.14,.16,.5,'#4b5053',0,.25,0)]),M.prop,0]];
  parts.bin=[[merge([bx(1.1,1,.9,'#ffffff',0,.62,0),bx(1.16,.12,.96,'#d8d8d8',0,1.18,0),bx(1,.12,.8,'#222222',0,.08,0)]),M.prop,1]];
  parts.rail=[[merge([bx(.07,.95,.07,'#33383b',-1,.475,0),bx(2,.05,.05,'#33383b',0,.9,0),bx(2,.035,.035,'#33383b',0,.5,0)]),M.prop,0]];
  parts.hedge=[[merge([-.75,-.25,.25,.75].map((x,i)=>{const l=tp[4].leaf.clone();l.scale(.62,.72,.62).rotateY(i*1.7).translate(x,-.02,0);return l})),LM,1]];parts.t5=[[tp[2].trunk,palmB,0],[tp[2].leaf,PM,1]];
  Object.assign(parts,REAL.props);await simplifierReady();const near=new Near(scene,q=='low'?24:42),LOW={};
  {const FAR={barrier:[900],plamp:[700],bench:[160],shrub:[900],ccar:[500,300]},FULL={barrier:9000,plamp:7000};for(const k in parts){const car=/^car/.test(k);if(!car&&!FAR[k])continue;if(FULL[k])parts[k]=parts[k].map(([g,m,t])=>[thin(g,FULL[k],.01),m,t]);LOW[k]=parts[k].map(([g,m,t],i)=>[thin(g,car?[700,120,650][i]:FAR[k][Math.min(i,FAR[k].length-1)],.06),m,t]);near.kind(k,parts[k])}}
  // ---------- landmarks and the facades modelled from photos: always there
  await tick('בונה את ציוני הדרך',.6);
  const fixed=new Map(),fixedScat={},FB=(x,z,k)=>{let b=fixed.get(k);if(!b)fixed.set(k,b=new Builder());return b},put0=(k,x,y,z,yaw,s=1,col=null)=>{(fixedScat[k]=fixedScat[k]||[]).push([x,y,z,yaw,s,col])};
  const loose=new THREE.Group(),lifted={add(...l){for(const m of l){if(m.matrixAutoUpdate===false&&m.geometry){const p=m.geometry.attributes.position;for(let i=0;i<p.count;i++)p.setY(i,p.getY(i)+H(p.getX(i),p.getZ(i)));p.needsUpdate=true;m.geometry.computeBoundingSphere()}else m.position.y+=H(m.position.x,m.position.z);loose.add(m)}}};
  const marks=landmarks({scene:lifted,D,B:FB,M,Q,ph,put:put0,keep,blds,roadAt,inPoly,nameQuad:nameQuadIn(k=>FB(0,0,k))});
  {const C=[];for(const r of D.r)if(r.j&&r.p.length>2){const[a,b,c]=[r.p[0],r.p[r.p.length>>1],r.p[0][0]==r.p.at(-1)[0]?r.p[r.p.length>>2]:r.p.at(-1)],d=2*(a[0]*(b[1]-c[1])+b[0]*(c[1]-a[1])+c[0]*(a[1]-b[1]));if(Math.abs(d)<.5)continue;const s=q=>q[0]**2+q[1]**2,x=(s(a)*(b[1]-c[1])+s(b)*(c[1]-a[1])+s(c)*(a[1]-b[1]))/d,z=(s(a)*(c[0]-b[0])+s(b)*(a[0]-c[0])+s(c)*(b[0]-a[0]))/d,R0=Math.hypot(a[0]-x,a[1]-z)-r.w/2;if(R0<1.2||R0>22||C.some(q=>Math.hypot(q.x-x,q.z-z)<6))continue;C.push({x,z,R:R0,n:r.n})}
    for(const c of C){const g=[];for(let i=0;i<24;i++)g.push([c.x+Math.cos(i/24*6.2832)*c.R,c.z+Math.sin(i/24*6.2832)*c.R]);ph.add(g,0,.24);const st=FB(0,0,'plain'),so=FB(0,0,'soil');for(let i=0;i<24;i++){const a=g[i],b=g[(i+1)%24],n=[Math.cos((i+.5)/24*6.2832),0,Math.sin((i+.5)/24*6.2832)],col=i%2?[.95,.94,.9]:[.35,.35,.36];st.quad([b[0],0,b[1]],[a[0],0,a[1]],[a[0],.22,a[1]],[b[0],.22,b[1]],n,0,1,0,.1,col);so.tri([c.x,.24,c.z],[b[0],.22,b[1]],[a[0],.22,a[1]],[0,1,0],[c.x/3,c.z/3],[b[0]/3,b[1]/3],[a[0]/3,a[1]/3],[1,1,1])}
      const big=c.R>3;put0(c.n=='כיכר מתקן החלומות'?'t0':big?'t2':'t4',c.x,.2,c.z,1,c.n=='כיכר מתקן החלומות'?.8:1);if(big){ph.box(c.x,c.z,.25,.25,0,0,3);for(let i=0;i<c.R*3;i++){const a=i*2.4,q=c.R*(.35+.5*((i*.618)%1));put0('t4',c.x+Math.cos(a)*q,.15,c.z+Math.sin(a)*q,a,.45+.3*((i*.37)%1),new THREE.Color(.95,1,.9))}}keep.push([c.x,c.z,c.R+1])}}
  const kept=(x,z)=>keep.some(k=>Math.hypot(x-k[0],z-k[1])<k[2]);
  // all names in a fixed order
  for(const b of D.b){if(b.S)for(const l of Object.values(b.S))for(const[,q]of l)itemOf({n:q.n,...signStyle(q.n,q.k)});if(b.n&&!b.k&&!b.f)itemOf({n:b.n,...signStyle(b.n,b.c||'inst')})}for(const a of D.a)if(a.n&&a.k!='pitch')itemOf({n:a.n,bg:'#1f5a3a',fg:'#f3f1e6'});
  // ---------- trees: the same list as the big game. kind, x, z, turn, size
  await tick('שותל עצים',.68);
  {const tr=rng(77),own=[...fixedScat.t0||[],...fixedScat.t2||[]];for(let i=0;i<TB.length;i+=5){const k=TB[i],x=TB[i+1]/10,z=TB[i+2]/10,s=TB[i+4]/100,rd=roadAt(x,z).d;if(k!=6&&rd<(k==4?.15:.3)||k<4&&inB(x,z,.5)||k==4&&inB(x,z,.2)||k<6&&kept(x,z)||k<4&&own.some(o=>Math.hypot(o[0]-x,o[2]-z)<3))continue;
      const g=.78+tr()*.4,col=k==5?[.95*g,.8*g,.5*g]:[g*(.92+tr()*.16),g,g*.92];C[cellOf(x,z)].t.push([k,x,z,TB[i+3]*Math.PI/180,k==0?s*1.12:k==1?.55+s*.42:k==4?.6+s*.45:k==6?1:s*.95,col]);if(k<4||k==5)ph.box(x,z,.2,.2,0,0,k==2||k==5?8:3.2)}}
  // parks: benches, lamps and shrubs
  for(const a of D.a){let x0=1e9,x1=-1e9,z0=1e9,z1=-1e9;for(const q of a.p){x0=Math.min(x0,q[0]);x1=Math.max(x1,q[0]);z0=Math.min(z0,q[1]);z1=Math.max(z1,q[1])}a.c=[(x0+x1)/2,(z0+z1)/2];a.size=(x1-x0)*(z1-z0);C[cellOf(...a.c)].a.push(a);
    if(['park','garden','playground','dog_park'].includes(a.k)){const R=rng(Math.abs(x0*31+z0*17)|0),m=clamp(a.size/6000,1,8);for(let i=0,b=0,l=0,s=0;i<220*m&&(b<5*m||l<3*m||s<9*m);i++){const x=lerp(x0,x1,R()),z=lerp(z0,z1,R());if(!inPoly(a.p,x,z)||inB(x,z,1.6))continue;const rd=roadAt(x,z).d,c=C[cellOf(x,z)].pre;if(rd<.5)continue;if(rd<1.4&&b<5*m){c.push(['bench',x,z,R()*6.28,1]);b++}else if(rd<2.4&&l<3*m){c.push(['plamp',x,z,R()*6,1]);l++}else if(s<9*m){c.push(['shrub',x,z,R()*6,.9+R()*.6]);s++}}}}
  // ---------- one block in full. A generator: the caller decides how long to work before the next frame
  function*block(c){const BS=new Map(),scat={},boxes=c.boxes=[],W1=[1,1,1],WK=[1.6,1.52,1.42],RC=[1.22,1.22,1.24],signs=new Map(),B=k=>{let b=BS.get(k);if(!b)BS.set(k,b=new Builder());return b},put=(k,x,y,z,yaw,s=1,col=null)=>{(scat[k]=scat[k]||[]).push([x,y,z,yaw,s,col])},box=(...a)=>boxes.push(ph.box(...a)),nameQuad=nameQuadIn(B);
    const numQuad=(A,B_,n,y0,y1,s)=>{const i=nums.indexOf(s);if(i<0)return;const u=(i%16)/16,v=1-(i>>4)/16;B('num').quad([A[0],y0,A[1]],[B_[0],y0,B_[1]],[B_[0],y1,B_[1]],[A[0],y1,A[1]],n,u,u+1/16,v-1/16,v,W1)};
    for(const b of c.b){yield;const r=rng(b.i*7919+3),p=b.p,n=p.length,{cx,cz}=b,{pub,biz,shed,shop,house,L,hip,g0,H,par,col,kind}=spec(b,r),w=B(kind),pl=B('plain');
    const balCol=r()<.4?null:r()<.5?col:hexc('#cfc4b2');
    for(let i=0;i<n;i++){const a=p[i],c=p[(i+1)%n],dx=c[0]-a[0],dz=c[1]-a[1],len=Math.hypot(dx,dz);if(len<.05)continue;const ux=dx/len,uz=dz/len,nn=[uz,0,-ux],P=(s,y,o=0)=>[a[0]+ux*s+uz*o,y,a[1]+uz*s-ux*o];
      const Q=(bb,s0,s1,y0,y1,u0,u1,v0,v1,cc=col)=>bb.quad(P(s0,y0),P(s1,y0),P(s1,y1),P(s0,y1),nn,u0,u1,v0,v1,cc);
      const bays=Math.max(1,Math.round(len/3.4)),off=r()*4|0,vo=r()*4|0;const blank=len<2.1||shed||house&&r()<.12;let fy=0;
      const biz_=b.S?.[i]?.sort((x,y)=>x[0]-y[0]);
      if(shop&&(len>4||biz_)){const mx=(a[0]+c[0])/2+nn[0]*4,mz=(a[1]+c[1])/2+nn[2]*4,rd=roadAt(mx,mz),k=Math.max(1,Math.round(len/4.6),Math.min(biz_?.length||0,Math.floor(len/2.5))),bay=[];for(const[s,q]of biz_||[]){let j=clamp(s/len*k|0,0,k-1),f=-1;for(let d=0;d<k&&f<0;d++)for(const e of[j-d,j+d])if(e>=0&&e<k&&!bay[e]){f=e;break}if(f>=0)bay[f]=q}if(biz_||rd.d<14&&!inB(mx,mz)){for(let j=0;j<k;j++){if(bay[j]){const w=len/k,m=(j+.5)*w,h=Math.min(.86,w/5.2),hw=Math.min(w*.47,h*2.9),q0=P(m-hw,0,.07),q1=P(m+hw,0,.07);nameQuad([q0[0],q0[2]],[q1[0],q1[2]],nn,3.02,3.02+h,{n:bay[j].n,...signStyle(bay[j].n,bay[j].k)})}const id=r()*16|0;Q(B('shop'),j*len/k,(j+1)*len/k,0,4,(id%4)/4,(id%4+1)/4,1-((id>>2)+1)/4,1-(id>>2)/4,[1,1,1]);if(r()<.45&&!bay[j]){const m=P((j+.5)*len/k,3.05,.75);pl.box(...m,len/k*.47,.04,.75,Math.atan2(-uz,ux),hexc(['#8b2f25','#1f4a3f','#d9d0bd','#2b3b55'][r()*4|0]))}}}else Q(pl,0,len,0,4,0,len/3,0,4/3);fy=1}
      else if(!house&&L>=3&&!pub){Q(pl,0,len,0,g0,0,len/3,0,g0/3,col.map(v=>v*.8));fy=1}
      const y0=fy?g0:0;if(blank)Q(pl,0,len,y0,H,0,len/3,0,(H-y0)/3);else Q(w,0,len,y0,H,off/4,(off+bays)/4,vo/4,(vo+L-fy)/4);
      if(par){Q(pl,0,len,H,H+par,0,len/3,0,.3);const q=[P(0,H+par),P(len,H+par),P(len,H+par,-.22),P(0,H+par,-.22)];pl.tri(q[0],q[3],q[1],[0,1,0],[0,0],[0,.1],[1,0],col);pl.tri(q[1],q[3],q[2],[0,1,0],[1,0],[0,.1],[1,.1],col);const m=[-nn[0],0,-nn[2]];pl.quad(P(len,H,-.22),P(0,H,-.22),P(0,H+par,-.22),P(len,H+par,-.22),m,0,len/3,0,.3,col)}
      if(!pub&&!house&&L>=3&&len>6.5&&!blank){const bw=len/bays,pat=r()*3|0;for(let j=0;j<bays;j++){if((j+pat)%3===0&&bays>2)continue;if(r()<.12)continue;const dp=.7,m=P((j+.5)*bw,0,dp),yaw=Math.atan2(-uz,ux),hw=bw*.46;if(inB(P((j+.5)*bw,0,1.6)[0],P((j+.5)*bw,0,1.6)[2]))continue;
          for(let f=fy;f<L;f++){const y=g0+(f-1)*3.1;if(f<1)continue;pl.box(m[0],y,m[2],hw,.1,dp,yaw,col);const e=P((j+.5)*bw,y+.6,dp*2-.05);(balCol?pl:B('glass')).box(...e,hw,.5,.05,yaw,balCol||[1,1,1]);if(!balCol)B('prop').box(e[0],y+1.12,e[2],hw,.025,.035,yaw,hexc('#aeb2b4'))
            for(const sd of[-1,1]){const g=P((j+.5)*bw+sd*hw,y+.6,dp);pl.box(...g,.05,.5,dp,yaw,balCol||col)}}}}
      if(b.F===i){if(b.h&&len>1.2){const s=Math.min(.8,len/2),q0=P(s-.19,0,.09),q1=P(s+.19,0,.09);numQuad([q0[0],q0[2]],[q1[0],q1[2]],nn,2.25,2.63,b.h)}
        if(b.n&&!/^\S+ \d+-\d+$/.test(b.n)){const w=Math.min(len*.9,b.n.length>16?6.2:4.8),h=w/5.33,y=shop&&!b.S?.[i]?3.0:g0+(shop?.2:-.75),m=len/2,q0=P(m-w/2,0,.1),q1=P(m+w/2,0,.1);nameQuad([q0[0],q0[2]],[q1[0],q1[2]],nn,Math.min(y,H-h),Math.min(y,H-h)+h,{n:b.n,...signStyle(b.n,b.c||'inst')})}}
      if(!shop&&len>5&&r()<.5){const f=1+(r()*(L-1)|0),m=P(r()*(len-2)+1,g0+(f-1)*3.1+.5,.22);if(L>1)put('ac',...m,Math.atan2(nn[0],nn[2]))}
    }
    if(hip){const l1=Math.hypot(p[1][0]-p[0][0],p[1][1]-p[0][1]),l2=Math.hypot(p[2][0]-p[1][0],p[2][1]-p[1][1]),q=l1>=l2?p:[p[1],p[2],p[3],p[0]],sh=Math.min(l1,l2),lo=Math.max(l1,l2),o=.55,rh=(sh/2)*.42,tl=B('tiles');
      const mid=(a,b)=>[(a[0]+b[0])/2,(a[1]+b[1])/2],e0=mid(q[3],q[0]),e1=mid(q[1],q[2]),t=Math.min(.5,sh/2/lo),r0=[lerp(e0[0],e1[0],t),lerp(e0[1],e1[1],t)],r1=[lerp(e1[0],e0[0],t),lerp(e1[1],e0[1],t)];
      const ex=q.map(a=>{const d=Math.hypot(a[0]-cx,a[1]-cz);return[a[0]+(a[0]-cx)/d*o*1.35,H-.18,a[1]+(a[1]-cz)/d*o*1.35]}),R0=[r0[0],H+rh,r0[1]],R1=[r1[0],H+rh,r1[1]],tc=hexc(['#ffffff','#e8d8cc','#d9b9a6'][r()*3|0]);
      const face=(vs)=>{const a=new V(...vs[0]),e=new V(...vs[1]).sub(a).normalize(),nm=new V().crossVectors(new V(...vs[2]).sub(a),e).normalize();if(nm.y<0)nm.negate();const up=new V().crossVectors(nm,e);const uv=v=>{const d=new V(...v).sub(a);return[d.dot(e)/2.2,Math.abs(d.dot(up))/2.4]};const N=nm.toArray();for(let i=1;i<vs.length-1;i++){const t=[vs[0],vs[i],vs[i+1]],w=new V().crossVectors(new V(...t[1]).sub(new V(...t[0])),new V(...t[2]).sub(new V(...t[0])));if(w.y<0)t.reverse();tl.tri(...t,N,...t.map(uv),tc)}};
      face([ex[0],ex[1],R1,R0]);face([ex[1],ex[2],R1]);face([ex[2],ex[3],R0,R1]);face([ex[3],ex[0],R0]);
      const wh=[.93,.92,.9];pl.tri(ex[0],ex[1],ex[2],[0,-1,0],[0,0],[1,0],[1,1],wh);pl.tri(ex[0],ex[2],ex[3],[0,-1,0],[0,0],[1,1],[0,1],wh);
    }else{const c=p.map(a=>new THREE.Vector2(...a)),rf=B('roof');for(const t of THREE.ShapeUtils.triangulateShape(c,[])){let v=t.map(i=>[p[i][0],H,p[i][1]]);const cr=(v[1][2]-v[0][2])*(v[2][0]-v[0][0])-(v[1][0]-v[0][0])*(v[2][2]-v[0][2]);if(cr<0)v.reverse();rf.tri(...v,[0,1,0],...v.map(a=>[a[0]/4,a[2]/4]),[1,1,1])}
      // solar water heaters + stair head: the signature Israeli roofscape
      if(b.a>90&&!shed){let x0=1e9,x1=-1e9,z0=1e9,z1=-1e9;for(const q of p){x0=Math.min(x0,q[0]);x1=Math.max(x1,q[0]);z0=Math.min(z0,q[1]);z1=Math.max(z1,q[1])}const want=pub?3:Math.min(26,L*3);let c=0;for(let z=z0+1.6;z<z1&&c<want;z+=3.2)for(let x=x0+1.6;x<x1&&c<want;x+=2.5)if(inPoly(p,x,z)&&polyDist(p,x,z)>1.5&&Math.hypot(x-cx,z-cz)>3.4&&r()<.8){put('solar',x,H,z,0);box(x,z,.6,.8,0,H,H+1.3);c++}
        if(L>2&&inPoly(p,cx,cz)&&polyDist(p,cx,cz)>2.4){const yaw=Math.atan2(-(p[1][1]-p[0][1]),p[1][0]-p[0][0]);pl.box(cx,H+1.25,cz,1.9,1.25,1.6,yaw,col);box(cx,cz,1.9,1.6,yaw,H,H+2.5)}}}
    }
    // roads
  const ribbon=(k,p,w,col,us)=>{const n=p.length,L=[],Rr=[];for(let i=0;i<n;i++){const a=p[Math.max(0,i-1)],b=p[i],c=p[Math.min(n-1,i+1)];let d1=[b[0]-a[0],b[1]-a[1]],d2=[c[0]-b[0],c[1]-b[1]];if(!i)d1=d2;if(i==n-1)d2=d1;const l1=Math.hypot(...d1)||1,l2=Math.hypot(...d2)||1;let nx=-(d1[1]/l1+d2[1]/l2),nz=d1[0]/l1+d2[0]/l2;const l=Math.hypot(nx,nz)||1;nx/=l;nz/=l;const m=Math.min(1.6,1/Math.max(.3,Math.abs(nx*-d1[1]/l1+nz*d1[0]/l1)));L.push([b[0]+nx*w/2*m,0,b[1]+nz*w/2*m]);Rr.push([b[0]-nx*w/2*m,0,b[1]-nz*w/2*m])}
    let s=0;const bb=B(k);for(let i=1;i<n;i++){const e=Math.hypot(p[i][0]-p[i-1][0],p[i][1]-p[i-1][1]);if(cellOf(p[i][0],p[i][1])!=c.i){s+=e;continue}const tl=k=='walk'?1.25:2.4,U=v=>us?us(v,s,e):[v[0]/tl,v[2]/tl],A=L[i-1],b=L[i],e2=Rr[i],d=Rr[i-1];const up=[0,1,0];const f=(x,y,z)=>{const cr=(y[2]-x[2])*(z[0]-x[0])-(y[0]-x[0])*(z[2]-x[2]);const t=cr<0?[z,y,x]:[x,y,z];bb.tri(...t,up,...t.map(U),col)};f(A,b,e2);f(A,e2,d);s+=e}};
  const disc=(k,x,z,r,col)=>{if(cellOf(x,z)!=c.i)return;const b=B(k),tl=k=='walk'?1.25:2.4;for(let i=0;i<18;i++){const a=i/18*6.2832,g=(i+1)/18*6.2832,p=[[x,0,z],[x+Math.cos(g)*r,0,z+Math.sin(g)*r],[x+Math.cos(a)*r,0,z+Math.sin(a)*r]];b.tri(...p,[0,1,0],...p.map(v=>[v[0]/tl,v[2]/tl]),col)}};
  for(const r of c.r){yield;const ends=[r.p[0],r.p.at(-1)];if(r.big){ribbon('walk',r.q,r.w+r.sw*2,WK);ends.forEach(e=>disc('walk',...e,r.w/2+r.sw,WK));ribbon('curb',r.q,r.w+.36,[.8,.79,.75]);ends.forEach(e=>disc('curb',...e,r.w/2+.18,[.8,.79,.75]));ribbon('road',r.q,r.w,RC);ends.forEach(e=>disc('road',...e,r.w/2,RC))}
    else ribbon(r.k=='service'?'road':'walk',r.q,r.w,r.k=='service'?[1.35,1.33,1.3]:[.95,.9,.84])}
  const paintM=(x,z,ux,uz,l,w,c=[.86,.86,.83])=>{const b=B('mark'),P=(s,o)=>[x+ux*s*l/2-uz*o*w/2,0,z+uz*s*l/2+ux*o*w/2],q=[P(-1,-1),P(1,-1),P(1,1),P(-1,1)],uv=v=>[v[0]/3,v[2]/3];b.tri(q[0],q[2],q[1],[0,1,0],uv(q[0]),uv(q[2]),uv(q[1]),c);b.tri(q[0],q[3],q[2],[0,1,0],uv(q[0]),uv(q[3]),uv(q[2]),c)};
  for(const r of c.r){if(!r.big)continue;const r1=rng(Math.abs(r.p[0][0]*97+r.p[0][1]*31)|0),park=r.fast?[0,0]:[r1()<.75,r1()<.6],blue=!r.fast&&r1()<.45,carry=3;
    for(let i=1;i<r.p.length;i++){const a=r.p[i-1],b=r.p[i],l=Math.hypot(b[0]-a[0],b[1]-a[1]);if(l<.1||cellOf((a[0]+b[0])/2,(a[1]+b[1])/2)!=c.i)continue;yield;const rr=rng(r.i*613+i*7);const ux=(b[0]-a[0])/l,uz=(b[1]-a[1])/l,at2=(s,o)=>[a[0]+ux*s-uz*o,a[1]+uz*s+ux*o],yaw=Math.atan2(-ux,-uz);
      for(let s=1;s<l;s+=2){const m=at2(s,0),nj=nearJ(...m);
        if(r.m&&(r.w>7||!r.o)&&nj>14&&(s|0)%6<2)paintM(...m,ux,uz,2.2,.13);
        if(blue&&nj>9)for(const sd of[-1,1]){const q=at2(s,sd*(r.w/2+.09));if(((s-1)/2)%2)paintM(...q,ux,uz,2,.17,[.12,.27,.55]);}}
      // zebra crossings where this road meets a junction
      for(const[e,s]of[[a,r.w/2+5],[b,l-r.w/2-5]])if((r.m||r.w>=7)&&l>26&&nearJ(...e)<.3&&rr()<(r.m?.95:.7))for(let k=-r.w/2+.6;k<r.w/2-.3;k+=1)paintM(...at2(s,k),ux,uz,3,.5);
      for(let s=carry;s<l;s+=6){const m=at2(s,0),nj=nearJ(...m);[-1,1].forEach((sd,q)=>{
          if(park[q]&&!(r.m&&(r.o||r.w<8))&&nj>12&&rr()<.55){const v=at2(s,sd*(r.w/2-1.05));if(!inB(...v,1)){const k=rr()<.55?0:rr()<.75?1:2,y=yaw+(sd<0?Math.PI:0)+(rr()-.5)*.05;if(rr()<.05)put('ccar',v[0],0,v[1],y);else put('car'+k,v[0],0,v[1],y,1,['#e9eaea','#e9eaea','#b9bdc0','#8a8f94','#2b2e32','#17191c','#7c1f1c','#22395c','#c9c2b2'][rr()*9|0]);box(...v,.92,2.12,y,0,.95);box(...v,.72,1.1,y,.9,k==2?1.8:1.45)}}
          const o=sd*(r.w/2+1.1);
          const ah=r.n=='אחוזה';if(ah&&sd>0&&nj>13)for(const e of[0,2,4]){const t=at2(s+e,r.w/2+.42);if(roadAt(...t).d>.2&&!inB(...t,.4)&&!keep.rail?.some(q=>Math.hypot(q[0]-t[0],q[1]-t[1])<(q[2]||1.6)))put('rail',t[0],0,t[1],Math.atan2(-uz,ux))}
          if(q==((i)&1)&&Math.round(s/6)%5==0){const t=at2(s,sd*(r.w/2+.45));if(roadAt(...t).d>.3&&!inB(...t,.3)){put('lamp',t[0],0,t[1],Math.atan2(sd*uz,-sd*ux));box(...t,.09,.09,0,0,6)}}
          // garden walls with hedges along residential streets
          if(!r.m&&rr()<.72){const f=at2(s+3,sd*(r.w/2+r.sw+.35)),g=[at2(s+.4,sd*(r.w/2+r.sw+.35)),at2(s+5.6,sd*(r.w/2+r.sw+.35))];if([f,...g].every(q=>roadAt(...q).d>1.3&&!inB(...q,.7)&&nearJ(...q)>7)){const h=.45+(rr()*3|0)*.13,y=Math.atan2(-uz,ux);B('stone').box(f[0],h,f[1],2.75,h,.13,y,[2.3,2.1,1.8],.5);B('plain').box(f[0],h*2+.03,f[1],2.8,.035,.18,y,[.92,.9,.86]);box(...f,2.75,.15,y,0,h*2+.06);}}
          if(r.w>=7&&nj>16&&rr()<.0035){const t=at2(s,sd*r.w*.16);const y=yaw+Math.PI/2+(rr()-.5)*.7;put('barrier',t[0],0,t[1],y,1.15);box(...t,.88,.33,y,0,.95)}
          if(rr()<.05){const t=at2(s,sd*(r.w/2+.7));if(roadAt(...t).d>.5&&!inB(...t,.8)&&!kept(...t)){put('bin',t[0],0,t[1],yaw,1,['#c96a26','#2f5e40','#4c5357','#2a5b93'][rr()*4|0]);box(...t,.55,.45,yaw,0,1.25)}}})}
      if(r.n&&nearJ(...a)<.3&&l>14){const k=r.n+Math.round(a[0]/20)+Math.round(a[1]/20);if(!signs.has(k)){const t=at2(r.w/2+4,r.w/2+1);if(roadAt(...t).d>.4&&!inB(...t,.6))signs.set(k,[t,Math.atan2(-uz,ux),nameIdx.get(r.n)])}}}}
    // pitches and park names
    for(const a of c.a)if(a.k=='pitch'){const court=a.size<2600;const v=THREE.ShapeUtils.triangulateShape(a.p.map(q=>new THREE.Vector2(...q)),[]);if(court)for(const t of v){const q=t.map(i=>[a.p[i][0],0,a.p[i][1]]),cr=(q[1][2]-q[0][2])*(q[2][0]-q[0][0])-(q[1][0]-q[0][0])*(q[2][2]-q[0][2]);if(cr<0)q.reverse();B('court').tri(...q,[0,1,0],...q.map(p=>[p[0]/3,p[2]/3]),[.24,.34,.3])}
      for(let i=0;i<a.p.length;i++){const p=a.p[i],q=a.p[(i+1)%a.p.length],l=Math.hypot(q[0]-p[0],q[1]-p[1]);if(l>1)paintM((p[0]+q[0])/2,(p[1]+q[1])/2,(q[0]-p[0])/l,(q[1]-p[1])/l,l,.12)}}
  for(const a of c.a){if(!a.n||a.k=='pitch')continue;let m=1e9,o=null;for(let i=0;i<a.p.length;i++){const p=a.p[i],q=a.p[(i+1)%a.p.length],l=Math.hypot(q[0]-p[0],q[1]-p[1]);if(l<4)continue;for(const t of[.3,.5,.7]){const x=lerp(p[0],q[0],t),z=lerp(p[1],q[1],t),d=roadAt(x,z).d;if(d>.8&&d<m&&!inB(x,z,1.5)){m=d;o=[x,z,(q[0]-p[0])/l,(q[1]-p[1])/l]}}}
    if(o){const[x,z,ux,uz]=o;for(const f of[1,-1]){const n=[uz*f,0,-ux*f],A=[x-ux*f*1.3+n[0]*.05,z-uz*f*1.3+n[2]*.05],C=[x+ux*f*1.3+n[0]*.05,z+uz*f*1.3+n[2]*.05];nameQuad(A,C,n,1.25,1.74,{n:a.n,bg:'#1f5a3a',fg:'#f3f1e6'})}const y=Math.atan2(-uz,ux);B('prop').box(x,1.5,z,1.34,.28,.035,y,hexc('#2b3a31'));for(const s of[-1.15,1.15])B('prop').box(x+ux*s,.65,z+uz*s,.05,.65,.05,y,hexc('#2b3a31'));box(x,z,1.3,.1,y,0,1.75)}}
    for(const[k,x,z,y,s]of c.pre){if(inB(x,z,.5))continue;put(k,x,0,z,y,s);if(k=='bench')box(x,z,.6,.25,y,0,.5);if(k=='plamp')box(x,z,.12,.12,0,0,3.8)}
    for(const[k,x,z,y,s,col]of c.t)put(k==6?'hedge':'t'+k,x,0,z,y,s,new THREE.Color(...col));
    // street name signs
    for(const[,[t,yaw,i]]of signs){const g=B('sign'+(i>>7)),j=i&127,u0=(j%8)/8,v1=1-(j>>3)/16,c=Math.cos(yaw),s=Math.sin(yaw);for(const f of[1,-1]){const n=[s*f,0,c*f],o=.02,P=(a,y)=>[t[0]+(a+.56)*c+n[0]*o,y,t[1]-(a+.56)*s+n[2]*o];g.quad(P(.52*f,2.45),P(-.52*f,2.45),P(-.52*f,2.97),P(.52*f,2.97),n,u0,u0+.125,v1-1/16,v1,W1)}B('prop').box(t[0],1.52,t[1],.04,1.52,.04,yaw,hexc('#4a5054'))}
    yield;const e=c.e=emit(BS,scat);yield*e.run()}
  // ---------- ground: triangles of 20 m, grass or paving by a mask drawn from the map
  await tick('מיישר את הגבעות',.76);
  const MW=q=='low'?2048:4096,MH=Math.round(MW*(G.z1-G.z0)/(G.x1-G.x0)),mc=document.createElement('canvas');mc.width=MW;mc.height=MH;const gx=mc.getContext('2d',{willReadFrequently:true});{const g=gx,s=MW/(G.x1-G.x0),path=(p,c)=>{g.beginPath();p.forEach(a=>g.lineTo((a[0]-G.x0)*s,(a[1]-G.z0)*s));g.closePath();g.fillStyle=c;g.fill()};g.fillStyle='#fff';g.fillRect(0,0,MW,MH);
    // open fields, and mixed ground around the houses
    g.lineJoin=g.lineCap='round';g.fillStyle='#a6a6a6';for(const b of D.b){g.beginPath();g.arc((b.cx-G.x0)*s,(b.cz-G.z0)*s,26*s,0,7);g.fill()}
    for(const b of D.b){path(b.p,b.a>285?'#000':'#666');g.strokeStyle=b.a>285?'#111':'#555';g.lineWidth=(b.a>285?6.2:3.4)*s;g.stroke()}g.filter=`blur(${1.8*s}px)`;g.drawImage(mc,0,0);g.filter='none';for(const a of D.a)if(a.k!='pitch')path(a.p,'#fff')}
  const md=gx.getImageData(0,0,MW,MH).data,m1=new Uint8Array(MW*MH);for(let i=0;i<m1.length;i++)m1[i]=md[i*4];mc.width=mc.height=1;const mt=new THREE.DataTexture(m1,MW,MH,THREE.RedFormat);mt.minFilter=THREE.LinearMipmapLinearFilter;mt.magFilter=THREE.LinearFilter;mt.generateMipmaps=true;mt.unpackAlignment=1;mt.needsUpdate=true;
  const gm=new THREE.MeshStandardMaterial({...Q.grass,roughness:1});gm.onBeforeCompile=s=>{s.uniforms.mask={value:mt};s.uniforms.pav={value:Q.paver.map};s.uniforms.g0={value:new THREE.Vector2(G.x0,G.z0)};s.uniforms.gs={value:new THREE.Vector2(G.x1-G.x0,G.z1-G.z0)};s.vertexShader=s.vertexShader.replace('#include <common>','#include <common>\nvarying vec2 vG;').replace('#include <fog_vertex>','vG=position.xz;');
    s.fragmentShader=s.fragmentShader.replace('#include <common>',`#include <common>
varying vec2 vG;uniform sampler2D mask,pav;uniform vec2 g0,gs;float h2(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}float n2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+1.),f.x),f.y);}`).replace('#include <map_fragment>',`#include <map_fragment>
vec2 mu=(vG-g0)/gs;float mk=(mu.x<0.||mu.y<0.||mu.x>1.||mu.y>1.)?.8:texture2D(mask,mu).r;float nn=n2(vG*.12)*.5+n2(vG*.6)*.3+n2(vG*3.)*.2;float gr=smoothstep(.42,.5,mk+(nn-.5)*.7);vec3 pc=mix(vec3(dot(texture2D(pav,vG/1.25).rgb,vec3(.33))),texture2D(pav,vG/1.25).rgb,.45)*vec3(1.75,1.7,1.6);vec3 grs=diffuseColor.rgb*mix(vec3(.74,.75,.6),vec3(.66,.74,.5),smoothstep(.55,.95,mk))*mix(.75,1.25,nn);diffuseColor.rgb=mix(pc,grs,gr);`)};
  const under=new THREE.Mesh(new THREE.PlaneGeometry(16000,16000).rotateX(-Math.PI/2),new THREE.MeshStandardMaterial({color:0x7d7a52,roughness:1}));under.position.set(CX,-46,CZ);scene.add(under);
  await tick('מצייר את העיר מרחוק',.8);const far=farCity({scene,C,CELL,G,D,H,gm,slope,q,rng});
  await tick('מחבר את הרחובות',.86);const net=roadNet(D,inB,H,lim),map=cityMap(D,blds,marks);
  // the fixed part
  {const e=emit(fixed,fixedScat);for(const _ of e.run());scene.add(e.g,loose);e.g.updateMatrixWorld(true);loose.updateMatrixWorld(true);far.fixed.push(...e.st);loose.traverse(m=>{if(m.isMesh)far.fixed.push(m)})}
  // ---------- blocks come and go with the camera
  const on=new Set();let job=null,reach=REACH[q]||110;const rect=(c,x,z)=>Math.hypot(Math.max(0,Math.abs(c.x-x)-CELL/2),Math.max(0,Math.abs(c.z-z)-CELL/2));
  function drop(c){on.delete(c);for(const b of c.boxes||[])ph.remove(b);if(c.e){for(const[k,l]of c.e.near)near.drop(k,l);c.e.g.removeFromParent();c.e.g.traverse(m=>{if(m.isInstancedMesh)m.dispose();else if(m.isMesh)m.geometry.dispose()})}c.e=c.boxes=null;c.state=0;far.show(c,true);W.version++}
  // ms: how long to work now; x, z: where detail is wanted; returns how many blocks are still missing
  function stream(x,z,ms){const end=performance.now()+ms;for(const c of on)if(rect(c,x,z)>reach+90)drop(c);let left=0;
    do{if(!job){let m=reach,n=null,m2=1e9;left=0;for(const c of C)if(!c.state){const d=rect(c,x,z);if(d<m){left++;const e=Math.hypot(c.x-x,c.z-z);if(e<m2){m2=e;n=c}}}if(!n)break;n.state=1;job={c:n,g:block(n)}}
      if(job.g.next().done){const c=job.c;job=null;c.state=2;on.add(c);scene.add(c.e.g);c.e.g.updateMatrixWorld(true);far.show(c,false);W.version++}}while(performance.now()<end);return left+(job?1:0)}
  const free=(x,z,m=1)=>!inB(x,z,m);
  const street=(x,z)=>{let m=60,o='';for(const s of RG.get(rk(x,z))||[])if(s.r.n){const d=segDist(x,z,...s.a,...s.b);if(d<m){m=d;o=s.r.n}}return o};
  // places for weapons: beside the way in of the buildings
  const spots=[];for(const b of D.b){if(b.k||b.a<45||b.F==null)continue;const e=edges(b)[b.F];if(!e||e.l<1.6)continue;for(const o of[1.6,2.4]){const x=e.a[0]+e.ux*e.l/2+e.uz*o,z=e.a[1]+e.uz*e.l/2-e.ux*o;if(!inB(x,z,.7)&&x>lim.x0&&x<lim.x1&&z>lim.z0&&z<lim.z1){spots.push({x,z,b});break}}}
  const maskAt=(x,z)=>{const i=Math.floor((x-G.x0)/(G.x1-G.x0)*MW),j=Math.floor((z-G.z0)/(G.z1-G.z0)*MH);return i<0||j<0||i>=MW||j>=MH?.8:m1[j*MW+i]/255},grass=makeGrass({scene,H,slope,inB,roadAt,maskAt,wind,q});
  const W={grass,D,C,H,ph,marks,near,far,stream,on,version:0,setReach:k=>reach=REACH[k]||110,...net,map,free,roadAt,street,hood:map.hood,spots,wind,blds,lim,frame:D.frame,M,stats:{buildings:D.b.length,trees:C.reduce((s,c)=>s+c.t.length,0)}};
  return W}
