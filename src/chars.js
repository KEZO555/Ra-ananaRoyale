// Skinned soldiers: Microsoft Rocketbox avatars and motion clips (MIT licence).
import * as THREE from 'three';
import {FBXLoader} from 'three/addons/loaders/FBXLoader.js';
import * as SK from 'three/addons/utils/SkeletonUtils.js';
import {mergeVertices} from 'three/addons/utils/BufferGeometryUtils.js';
import {gunGeo,GUNS} from './weapons.js';
import {clamp,lerp,damp,angDiff} from './util.js';
const V=THREE.Vector3,Q=THREE.Quaternion,NAMES=['Military_Male_01','Military_Male_03','Military_Male_04','Military_Female_01'];
const TINT=[[1,1,1],[.78,.8,.56],[1.08,.93,.72],[.6,.66,.72]];
const KEEP=['body','head','helmet','equipment'];// some avatars also carry a knife or holster pistol; those parts are skipped
const T=[],CLIP={};let FP=null;
function tidy(g,filter){// sort triangles by material, drop unwanted ones, index
  const n=g.attributes.position.count/3,by=[];for(const q of g.groups)for(let i=q.start/3;i<(q.start+q.count)/3&&i<n;i++)if(!filter||filter(i,q.materialIndex))(by[q.materialIndex]=by[q.materialIndex]||[]).push(i);
  const tot=by.reduce((s,l)=>s+(l?l.length:0),0),o=new THREE.BufferGeometry();for(const[k,a]of Object.entries(g.attributes)){if(!['position','normal','uv','skinIndex','skinWeight'].includes(k))continue;const z=a.itemSize*3,arr=new a.array.constructor(tot*z);let p=0;for(const l of by)if(l)for(const t of l){arr.set(a.array.subarray(t*z,t*z+z),p);p+=z}o.setAttribute(k,new THREE.BufferAttribute(arr,a.itemSize,a.normalized))}
  const m=mergeVertices(o,1e-4);let s=0;by.forEach((l,i)=>{if(l){m.addGroup(s,l.length*3,i);s+=l.length*3}});return m}
export async function loadChars(){
  const man=new THREE.LoadingManager();man.setURLModifier(u=>/\.(tga|png|jpg|bmp|tif)$/i.test(u)?'data:image/gif;base64,R0lGODlhAQABAAAAACH5BAEKAAEALAAAAAABAAEAAAICTAEAOw==':u);
  const F=new FBXLoader(man),TL=new THREE.TextureLoader(),tx=async(u,s)=>{const t=await TL.loadAsync(u);t.wrapS=t.wrapT=THREE.RepeatWrapping;t.anisotropy=8;if(s)t.colorSpace=THREE.SRGBColorSpace;return t};
  const clips=['m_idle_neutral_01','m_walk_neutral','m_run_neutral','m_run_fast_01','m_crouch_idle'];
  await Promise.all([...clips.map(async(n,i)=>{const c=(await F.loadAsync(`./assets/anim/${n}.fbx`)).animations[0];
      c.tracks=c.tracks.filter(t=>{const[b,p]=t.name.split('.');if(p=='scale'||/Finger|Footsteps|Helper|Mouth|Lip|Eye|Cheek|Jaw|Tongue|Masseter|Caninus|Nose|Nub/.test(b))return false;if(p=='position'){if(b!='Bip01')return false;for(let k=0;k<t.values.length;k+=3)t.values[k]=t.values[k+2]=0}return true});CLIP[['idle','walk','run','fast','crouch'][i]]=c}),
    ...NAMES.map(async(n,i)=>{const g=await F.loadAsync(`./assets/chars/${n}.fbx`);let mesh;g.traverse(o=>{if(o.isSkinnedMesh)mesh=o});for(const o of g.children.slice())if(o.isLight||/Footsteps/.test(o.name))g.remove(o);
      const parts=mesh.material.map(m=>m.name.replace(/^s[mf]\d+_/,''));const maps=await Promise.all(parts.map(async p=>!KEEP.includes(p)?{}:({map:await tx(`./assets/chars/${n}_${p}_color.webp`,true),normalMap:await tx(`./assets/chars/${n}_${p}_normal.webp`)})));
      const raw=mesh.geometry;if(!i){const names=mesh.skeleton.bones.map(b=>b.name),si=raw.attributes.skinIndex,sw=raw.attributes.skinWeight,ok=names.map(x=>/_[LR]_(UpperArm|Forearm|Hand|Finger)/.test(x)),bi=parts.indexOf('body');FP={src:g,geo:tidy(raw,(t,m)=>{if(m!=bi)return false;for(let k=0;k<3;k++){let s=0;for(let c=0;c<4;c++)if(ok[si.getComponent(t*3+k,c)])s+=sw.getComponent(t*3+k,c);if(s<.55)return false}return true}),mat:new THREE.MeshStandardMaterial({...maps[bi],roughness:.86,color:new THREE.Color(.86,.88,.68)}),bi}}
      mesh.geometry=tidy(raw,(t,m)=>KEEP.includes(parts[m]));mesh.castShadow=mesh.receiveShadow=true;mesh.boundingSphere=new THREE.Sphere(new V(0,0,0),230);
      T[i]={g,mats:TINT.map(c=>parts.map((p,k)=>new THREE.MeshStandardMaterial({...maps[k],roughness:p=='head'?.62:.85,metalness:0,color:p=='head'?0xffffff:new THREE.Color(...c)})))}})])}
const _a=new V(),_b=new V(),_c=new V(),_d=new V(),_e=new V(),_q=new Q(),_r=new Q(),_m=new THREE.Matrix4(),_n=new THREE.Matrix4();
const wp=(o,v)=>v.setFromMatrixPosition(o.matrixWorld);
function turn(b,q){b.getWorldQuaternion(_r);_r.premultiply(q);b.parent.getWorldQuaternion(_q).invert();b.quaternion.copy(_q.multiply(_r));b.updateMatrixWorld(true)}
const _t=new Q();function aim(b,ch,to){wp(b,_a);wp(ch,_b).sub(_a).normalize();_c.copy(to).sub(_a).normalize();turn(b,_t.setFromUnitVectors(_b,_c))}
const _u=new V(),_dir=new V(),_pl=new V(),_el=new V();
function ik(A,to,pole){wp(A.up,_u);const a=wp(A.fo,_a).distanceTo(_u),b=wp(A.ha,_b).distanceTo(_a);_dir.copy(to).sub(_u);const d=clamp(_dir.length(),Math.abs(a-b)+.01,a+b-.002);_dir.normalize();const c=clamp((a*a+d*d-b*b)/(2*a*d),-1,1);_pl.copy(pole).addScaledVector(_dir,-pole.dot(_dir)).normalize();_el.copy(_u).addScaledVector(_dir,a*c).addScaledVector(_pl,a*Math.sqrt(1-c*c));aim(A.up,A.fo,_el);const w=_e.copy(_u).addScaledVector(_dir,d);aim(A.fo,A.ha,w)}
const basis=(m,f,k)=>{const x=_a.copy(f).normalize(),y=_b.copy(k).addScaledVector(x,-k.dot(x)).normalize();return m.makeBasis(x,y,_c.crossVectors(x,y))};
const _f=new V(),_k=new V();function orient(A,f,k){wp(A.ha,_d);_f.copy(wp(A.mid,_a)).sub(_d);_k.copy(wp(A.idx,_a)).sub(wp(A.pin,_b));basis(_m,_f,_k);basis(_n,f,k);turn(A.ha,_t.setFromRotationMatrix(_n.multiply(_m.transpose())))}
function rig(root){const B={};root.traverse(o=>{if(o.isBone)B[o.name.replace('Bip01_','')]=o});B.root=root.getObjectByName('Bip01');for(const s of['L','R']){B['arm'+s]={up:B[s+'_UpperArm'],fo:B[s+'_Forearm'],ha:B[s+'_Hand'],idx:B[s+'_Finger1'],mid:B[s+'_Finger2'],pin:B[s+'_Finger4']||B[s+'_Finger3']}}return B}
function curl(B,s,amt,trigger){for(let i=1;i<5;i++)for(const j of['','1','2']){const b=B[`${s}_Finger${i}${j}`];if(b){const k=(s=='R'&&i==1&&trigger?.55:1)*amt*(j?1:.8);b.quaternion.multiply(_t.setFromAxisAngle(_a.set(0,0,1),k))}}const t=B[s+'_Finger01'];if(t)t.quaternion.multiply(_t.setFromAxisAngle(_a.set(0,0,1),amt*.3))}
const lh=k=>gunGeo(k).lh;
export class Soldier{
  constructor(scene,i,chuteGeo,chuteMat){const t=T[i%T.length];this.root=new THREE.Group();this.body=new THREE.Group();this.root.add(this.body);const m=this.m=SK.clone(t.g);m.scale.setScalar(.01*(.97+((i*37)%7)*.01));m.rotation.y=Math.PI;this.body.add(m);m.traverse(o=>{if(o.isSkinnedMesh){this.mesh=o;o.material=t.mats[(i*5+(i>>2))%TINT.length];o.boundingSphere=new THREE.Sphere(new V(),230);o.castShadow=o.receiveShadow=true}});
    this.B=rig(m);curl(this.B,'R',.95,true);curl(this.B,'L',.8);this.mx=new THREE.AnimationMixer(m);this.A={};for(const k in CLIP){const a=this.A[k]=this.mx.clipAction(CLIP[k]);a.play();a.time=Math.random()*CLIP[k].duration;a.setEffectiveWeight(k=='idle'?1:0)}
    this.gun=new THREE.Mesh();this.mag=new THREE.Mesh();this.gun.castShadow=true;this.gun.add(this.mag);this.root.add(this.gun);this.chute=new THREE.Mesh(chuteGeo,chuteMat);this.chute.position.y=3.1;this.chute.castShadow=true;this.chute.visible=false;this.root.add(this.chute);
    this.dead=0;this.aim=0;this.cr=0;this.ly=0;this.ft=0;this.kick=0;this.arm('rifle');scene.add(this.root)}
  arm(k){const g=gunGeo(k);this.gun.geometry=g.body;this.gun.material=g.bm;this.mag.geometry=g.mag;this.mag.material=g.mm;this.k=k}
  // s:{speed,rel,crouch,aim,pitch,fly,reload}  rel = movement direction relative to facing
  pose(dt,s,dist=0){this.ft+=dt;if(dist>45&&(this.fr=(this.fr||0)+1)%(dist>110?4:2))return;dt=this.ft;this.ft=0;const A=this.A,B=this.B,v=s.speed||0;
    if(this.dead>0){if(this.dead>=1)return;this.dead=Math.min(1,this.dead+dt*1.9);const e=1-(1-this.dead)**2.4;this.body.rotation.set(this.fd*e*1.5,0,.18*e);this.body.position.y=.1*e;this.gun.visible=false;if(this.dead<.12)return;for(const[b,z]of[['L_Calf',.045],['R_Calf',.02],['L_Forearm',.05],['R_UpperArm',.035],['Spine1',.012]])if(B[b])B[b].quaternion.multiply(_t.setFromAxisAngle(_a.set(0,0,1),-z*dt*60*(1-this.dead)));return}
    const c=this.cr=damp(this.cr,s.crouch?1:0,9,dt),mv=clamp(v/1.2),run=clamp((v-2)/1.6),fast=clamp((v-4.6)/1);this.aim=damp(this.aim,s.aim?1:0,9,dt);
    let rel=v>.5?s.rel||0:0,dir=1;if(Math.abs(rel)>1.9){rel=angDiff(0,rel+Math.PI);dir=-1}this.ly=damp(this.ly,clamp(rel,-1.1,1.1),8,dt);
    const W={idle:(1-mv)*(1-c),walk:mv*(1-run)*(1-c*.45),run:mv*run*(1-fast)*(1-c*.45),fast:mv*fast,crouch:c*(1-mv*.55)};if(s.fly){for(const k in W)W[k]=0;W.idle=1}
    for(const k in W){A[k].setEffectiveWeight(W[k]);A[k].timeScale=dir*(k=='walk'?v/1.45:k=='run'?v/3.7:k=='fast'?v/5.4:1)}this.mx.update(dt);
    this.body.rotation.y=this.ly;this.root.updateMatrixWorld(true);const y=this.root.rotation.y,fx=-Math.sin(y),fz=-Math.cos(y),rx=Math.cos(y),rz=-Math.sin(y);
    if(B.Spine1&&!s.fly){turn(B.Spine1,_t.setFromAxisAngle(_a.set(0,1,0),-this.ly*.95));turn(B.Spine2,_t.setFromAxisAngle(_a.set(rx,0,rz),(s.pitch||0)*.45*this.aim-.1*run))}
    const P=(r,u,f,o)=>o.set(rx*r+fx*f,u,rz*r+fz*f),L=this.aim;
    if(s.fly){this.gun.visible=false;const h=wp(B.Neck,new V());for(const sd of[-1,1])ik(sd<0?B.armL:B.armR,P(sd*.3,.5,.06,new V()).add(h),P(sd,0,-.3,new V()));return}
    this.gun.visible=true;const ch=wp(B.Neck,new V()),pis=this.k=='pistol',p=(s.pitch||0)*L,ru=s.reload>0?Math.sin(clamp(s.reload)*Math.PI):0;this.kick=damp(this.kick,0,16,dt);
    const off=P(lerp(.03,pis?.05:.135,L),lerp(-.33,pis?.1:.0,L)+Math.sin(p)*.12,lerp(.27,pis?.47:.25,L)-this.kick*.05,new V()).add(ch);const e=new THREE.Euler(lerp(-.38,p,L)-ru*.25,lerp(.62,0,L)+ru*.2,ru*.35,'YXZ');this.gun.quaternion.setFromEuler(e);this.gun.position.copy(this.root.worldToLocal(off));this.gun.updateMatrixWorld(true);
    const gq=new Q().setFromRotationMatrix(this.gun.matrixWorld),D=(a,b,c)=>new V(a,b,c).applyQuaternion(gq),G=(a,b,c)=>new V(a,b,c).applyMatrix4(this.gun.matrixWorld);
    ik(B.armR,G(.028,pis?-.02:-.05,.09),P(.75,-.8,-.25,new V()));orient(B.armR,D(-.1,-.12,-1),D(0,1,-.15));const l=lh(this.k);
    if(pis){ik(B.armL,G(-.035,-.07,.06),P(-.7,-.8,0,new V()));orient(B.armL,D(.45,0,-1),D(0,1,0))}else{ik(B.armL,G(l[0]-.035-ru*.04,l[1]-.055-ru*.1,l[2]+.075+ru*.14),P(-.55,-1,0,new V()));orient(B.armL,D(.3,.28,-1),D(-1,.35,0))}
    if(B.Neck&&L>.01)turn(B.Head,_t.setFromAxisAngle(_a.set(rx,0,rz),p*.4))}
  hits(){const B=this.B,o=[];const a=(b,r,h,m,u=0)=>{if(B[b]){const p=wp(B[b],new V());p.y+=u;o.push([p,r,h,m])}};a('Head',.135,1,2,.08);a('Spine2',.215,0,1,.04);a('Spine1',.205,0,1);a('Spine',.19,0,1,-.06);for(const s of['L','R']){a(s+'_Calf',.12,0,.75);a(s+'_Foot',.1,0,.75,.05);const t=B[s+'_Thigh'],c=B[s+'_Calf'];if(t&&c)o.push([wp(t,new V()).lerp(wp(c,new V()),.45),.13,0,.8]);a(s+'_Forearm',.075,0,.75)}return o}
  die(front){this.dead=.001;this.fd=front?1:-1}
  remove(){this.mx.stopAllAction();this.root.removeFromParent();this.mesh.skeleton.dispose()}
}
const _h=new V(),_g=new V();
// Camera-only trick: when the weapon is further than the arm can reach, slide the (off-screen) shoulder towards it.
function reach(A,to){const b=A.up;A.rest=A.rest||b.position.clone();b.position.copy(A.rest);b.updateMatrixWorld(true);wp(b,_h);const L=wp(A.fo,_a).distanceTo(_h)+wp(A.ha,_b).distanceTo(_a);_g.copy(to).sub(_h);const d=_g.length();if(d>L*.94){_h.addScaledVector(_g.normalize(),d-L*.94);b.position.copy(b.parent.worldToLocal(_h));b.updateMatrixWorld(true)}return to}
// First-person arms: the same body mesh, arms only, solved onto the weapon in camera space.
export class Arms{
  constructor(parent,hook){this.h=new THREE.Group();parent.add(this.h);const m=SK.clone(FP.src);m.scale.setScalar(.01);m.rotation.y=Math.PI;m.position.set(0,-1.66,.04);this.h.add(m);m.traverse(o=>{if(o.isSkinnedMesh){this.mesh=o;o.geometry=FP.geo;const a=[];a[FP.bi]=FP.mat;for(let i=0;i<8;i++)a[i]=a[i]||FP.mat;o.material=a;o.frustumCulled=false;o.castShadow=false;o.receiveShadow=true;o.renderOrder=50;hook(o)}});this.B=rig(m);curl(this.B,'R',.95,true);curl(this.B,'L',.8);this.k=null}
  update(cam,gun,l,k,mag){const B=this.B;this.h.updateWorldMatrix(true,true);const cq=cam.getWorldQuaternion(new Q()),gq=new Q().setFromRotationMatrix(gun.matrixWorld),C=(a,b,c)=>new V(a,b,c).applyQuaternion(cq),D=(a,b,c)=>new V(a,b,c).applyQuaternion(gq),G=(a,b,c)=>new V(a,b,c).applyMatrix4(gun.matrixWorld);
    const pis=k=='pistol';ik(B.armR,reach(B.armR,pis?G(.032,-.016,.092):k=='sniper'?G(.034,-.035,.1):G(.034,-.05,.092)),C(.8,-1,.1));orient(B.armR,D(-.1,-.1,-1),D(0,1,-.15));
    if(pis&&mag<.02){ik(B.armL,reach(B.armL,G(-.05,-.045,.078)),C(-.8,-1,0));orient(B.armL,D(.42,.05,-1),D(0,1,0))}else{ik(B.armL,reach(B.armL,G(l.x-.03,l.y-.05,l.z+.085)),C(-.7,-1,0));orient(B.armL,D(.32,.25,-1),D(-1,.35,0))}}
}
