// Shared helpers: loads the pilot photos with full poses from the SfM files. Game metres: x east, y up, z south.
import fs from 'fs'; import zlib from 'zlib';
export const rot=r=>{const t=Math.hypot(...r)||1e-12,[x,y,z]=r.map(v=>v/t),c=Math.cos(t),s=Math.sin(t),C=1-c;return[[c+x*x*C,x*y*C-z*s,x*z*C+y*s],[y*x*C+z*s,c+y*y*C,y*z*C-x*s],[z*x*C-y*s,z*y*C+x*s,c+z*z*C]]};
export const mul=(A,B)=>A.map(r=>B[0].map((_,j)=>r[0]*B[0][j]+r[1]*B[1][j]+r[2]*B[2][j])),T=A=>A[0].map((_,j)=>A.map(r=>r[j])),mv=(A,v)=>A.map(r=>r[0]*v[0]+r[1]*v[1]+r[2]*v[2]);
export const ang=(A,B)=>{const M=mul(A,T(B));return Math.acos(Math.max(-1,Math.min(1,(M[0][0]+M[1][1]+M[2][2]-1)/2)))*57.2958};
const LAT=32.18275,LON=34.8715;export const toGame=(lon,lat)=>[(lon-LON)*94235,(LAT-lat)*110900];
// world used by OpenSfM is east,north,up about reference_lla
export function load(D){const P=JSON.parse(fs.readFileSync(D+'photos.json')),C={};for(const f of fs.readdirSync(D+'sfm'))if(f.endsWith('.bin')){let d=JSON.parse(zlib.inflateSync(fs.readFileSync(D+'sfm/'+f)));d=Array.isArray(d)?d[0]:d;C[f.slice(0,-4)]=d}
  for(const p of P){const d=C[p.sfm_cluster];if(!d)continue;let b=null,m=.6;for(const[k,s]of Object.entries(d.shots)){const e=Math.abs(s.capture_time-p.captured_at/1000);if(s.skey==p.sequence&&e<m){m=e;b=s}}if(!b)continue;const R=rot(b.rotation),c=mv(T(R),b.translation).map(v=>-v),[rx,rz]=toGame(d.reference_lla.longitude,d.reference_lla.latitude);p.R=R;p.c=[c[0]+rx,-c[1]+rz,c[2]];p.cam=d.cameras[b.camera];p.g=p.computed_geometry?toGame(...p.computed_geometry.coordinates):null}
  return{P,C}}
