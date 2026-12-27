// CC0 scanned models from Poly Haven, flattened to one geometry per material.
import * as THREE from 'three';
import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js';
import {mergeGeometries} from 'three/addons/utils/BufferGeometryUtils.js';
const L=new GLTFLoader();
export async function model(name,{keep=()=>true,fix=()=>{},xf=null}={}){
  const g=(await L.loadAsync(`./assets/models/${name}/${name}.gltf`)).scene;fix(g);g.updateMatrixWorld(true);const by=new Map();
  g.traverse(m=>{if(!m.isMesh||m.material.transparent)return;let n=m;while(n&&!n.name.startsWith(name))n=n.parent;if(!keep(n?.name||m.name))return;const q=(m.geometry.index?m.geometry.toNonIndexed():m.geometry.clone()).applyMatrix4(m.matrixWorld);if(xf)q.applyMatrix4(xf);for(const k of Object.keys(q.attributes))if(!['position','normal','uv'].includes(k))q.deleteAttribute(k);
    (by.get(m.material)||by.set(m.material,[]).get(m.material)).push(q)});
  return[...by].map(([mat,gs])=>{for(const t of[mat.map,mat.normalMap,mat.roughnessMap])if(t)t.anisotropy=8;return{geo:mergeGeometries(gs),mat}})}
export const REAL={};
const X=(x,y,z,s=1)=>new THREE.Matrix4().makeTranslation(x,y,z).multiply(new THREE.Matrix4().makeRotationY(Math.PI/2)).multiply(new THREE.Matrix4().makeScale(s,s,s));
const one=p=>({geo:mergeGeometries(p.map(q=>q.geo),true),mat:p.map(q=>q.mat)});
export async function loadModels(){
  const pin=s=>g=>{const o=g.getObjectByName(s);if(o)o.position.set(0,0,0)};const P=n=>/_pistol_a$|_slide_a$|_hammer_a$|_trigger_a$/.test(n);
  const[pb,pm,rb,rm,bench,barrier,lamp,shrub,ccar,ammo,crate]=await Promise.all([
    model('service_pistol',{keep:P,xf:X(0,0,.0)}),model('service_pistol',{keep:n=>/magazine_loaded$/.test(n),fix:pin('service_pistol_magazine_loaded'),xf:X(0,0,0)}),
    model('bolt_action_rifle_7_62',{keep:n=>!/bullet|bolt_a$/.test(n),xf:X(0,0,-.29)}),model('bolt_action_rifle_7_62',{keep:n=>/bolt_a$/.test(n),xf:X(0,0,-.29)}),
    model('painted_wooden_bench'),model('concrete_road_barrier'),model('street_lamp_01'),model('shrub_02',{keep:n=>/_b$/.test(n)}),model('covered_car'),model('ammo_box'),model('old_military_crate',{keep:n=>/_a$/.test(n),xf:new THREE.Matrix4().makeTranslation(.5,0,0)})]);
  REAL.guns={pistol:{body:one(pb),mag:one(pm)},sniper:{body:one(rb),mag:one(rm)}};
  const pr=l=>l.map(p=>[p.geo,p.mat,0]);REAL.props={bench:pr(bench),barrier:pr(barrier),plamp:pr(lamp),shrub:pr(shrub),ccar:pr(ccar),crate:pr(crate)};REAL.ammo=one(ammo);return REAL}
