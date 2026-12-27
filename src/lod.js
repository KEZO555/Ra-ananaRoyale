// Level of detail for the instanced street furniture: light geometry everywhere, full geometry only near the camera.
import * as THREE from 'three';
import {mergeVertices} from 'three/addons/utils/BufferGeometryUtils.js';
import {MeshoptSimplifier as S} from 'three/addons/libs/meshopt_simplifier.module.js';
export const tris=g=>(g.index?g.index.count:g.attributes.position.count)/3;
export async function simplifierReady(){await S.ready}
export function thin(geo,target,err=.05){if(tris(geo)<=target)return geo;const g=mergeVertices(geo,1e-4),pos=new Float32Array(g.attributes.position.array),idx=new Uint32Array(g.index.array);
  let[r]=S.simplify(idx,pos,3,target*3,err,[]);if(r.length>target*3*1.6&&S.simplifySloppy)[r]=S.simplifySloppy(idx,pos,3,null,target*3,err*1.5);const o=new THREE.BufferGeometry();
  // compact: keep only the vertices still in use
  const map=new Int32Array(g.attributes.position.count).fill(-1);let n=0;for(const i of r)if(map[i]<0)map[i]=n++;for(const[k,a]of Object.entries(g.attributes)){const b=new a.array.constructor(n*a.itemSize);for(let i=0;i<map.length;i++)if(map[i]>=0)for(let c=0;c<a.itemSize;c++)b[map[i]*a.itemSize+c]=a.array[i*a.itemSize+c];o.setAttribute(k,new THREE.BufferAttribute(b,a.itemSize,a.normalized))}
  o.setIndex(new THREE.BufferAttribute(new Uint32Array(r.map(i=>map[i])),1));return o}
const Z=new THREE.Matrix4().makeScale(0,0,0);
// Full models only near the camera. Every kind has one shared set of full models; blocks of the city add and remove their items as they come and go.
export class Near{// items: {x,z,m:Matrix4,color,slots:[[lowMesh,index]...]}
  constructor(scene,R=42){this.R=R;this.kinds={};this.scene=scene;this.last=null}
  kind(k,parts,cap=48){if(this.kinds[k])return;const hi=parts.map(([geo,mat,tint])=>{const m=new THREE.InstancedMesh(geo,mat,cap);m.count=0;m.frustumCulled=false;m.receiveShadow=true;if(tint)for(let i=0;i<cap;i++)m.setColorAt(i,new THREE.Color(1,1,1));this.scene.add(m);return m});this.kinds[k]={hi,items:new Set(),cap,on:new Set()}}
  add(k,items){for(const e of items)this.kinds[k].items.add(e);this.last=null}
  drop(k,items){const q=this.kinds[k];for(const e of items){q.items.delete(e);q.on.delete(e)}this.last=null}
  update(p,high){if(this.last&&Math.hypot(p.x-this.last.x,p.z-this.last.z)<4)return;this.last={x:p.x,z:p.z};const R2=this.R**2;
    for(const k of Object.values(this.kinds)){const c=[];if(!high)for(const e of k.items){const d=(e.x-p.x)**2+(e.z-p.z)**2;if(d<R2)c.push([d,e])}c.sort((a,b)=>a[0]-b[0]);const on=new Set(c.slice(0,k.cap).map(q=>q[1]));
      for(const e of k.on)if(!on.has(e))for(const[m,i]of e.slots){m.setMatrixAt(i,e.m);m.instanceMatrix.needsUpdate=true}
      for(const e of on)if(!k.on.has(e))for(const[m,i]of e.slots){m.setMatrixAt(i,Z);m.instanceMatrix.needsUpdate=true}
      let i=0;for(const e of on){for(const h of k.hi){h.setMatrixAt(i,e.m);if(h.instanceColor&&e.color)h.setColorAt(i,e.color)}i++}
      for(const h of k.hi){h.count=i;h.visible=i>0;h.instanceMatrix.needsUpdate=true;if(h.instanceColor)h.instanceColor.needsUpdate=true}k.on=on}}
}
