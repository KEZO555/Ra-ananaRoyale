// Photographed street: a 3D reconstruction (Gaussian splats) made from real 360 photos, drawn in place of the modelled city.
// Walking and collisions still use the game's own model. Loaded only when chosen.
import * as THREE from 'three';
import {H} from './terrain.js';
export const PHOTO={file:'./assets/photo/beit-chabad.spz',x:300,z:245,   // game position of the reconstruction's origin
  box:[262,338,226,268],                                                 // where it holds up: x0,x1,z0,z1
  start:[304,249,297,7,268]};
export async function loadPhoto(R,onProgress,file=PHOTO.file){
  const {SparkRenderer,SplatMesh}=await import('@sparkjsdev/spark');const meta=await (await fetch(PHOTO.file.replace(/\.\w+$/,'.json'))).json(),scene=new THREE.Scene();scene.background=new THREE.Color(meta.sky||'#a9bdd6');
  const spark=new SparkRenderer({renderer:R.r,maxStdDev:Math.sqrt(8)});scene.add(spark);
  const mesh=new SplatMesh({url:file,onProgress:e=>e.lengthComputable&&onProgress?.(e.loaded/e.total)});mesh.rotation.x=-Math.PI/2;mesh.position.set(PHOTO.x,0,PHOTO.z);scene.add(mesh);await mesh.initialized;
  // the real street slopes about 1 percent and the game's is flat: the eye follows the real one
  const g=meta.ground;return{scene,mesh,ground:(x,z)=>g[0]*(x-PHOTO.x)+g[1]*-(z-PHOTO.z)+g[2],
    draw(cam){const r=R.r,tm=r.toneMapping,y=cam.position.y;r.toneMapping=THREE.NoToneMapping;cam.position.y=y-H(cam.position.x,cam.position.z)+this.ground(cam.position.x,cam.position.z);cam.updateMatrixWorld(true);r.setRenderTarget(null);r.info.reset();r.clear();r.render(scene,cam);cam.position.y=y;r.toneMapping=tm}}}
