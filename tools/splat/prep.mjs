// Builds a COLMAP-format training set from the 360 photos: flat views cut from each panorama, masks that hide the camera car, SfM points.
// node tools/splat/prep.mjs <out dir> <align.json|-> <group,group|all> [size]
import fs from 'fs'; import {spawn} from 'child_process'; import {load,mul} from './lib.mjs';
const [,,OUT,AL,GR,SZ='1200']=process.argv,D='source-assets/pilot-mid/',{P,C}=load(D);
import {MT,at} from './roof.mjs';
export const X0=300,Z0=245;
const align=AL&&AL!='-'?JSON.parse(fs.readFileSync(AL)):{};
const key=p=>p.sfm_cluster+'_'+p.merge_cc,S=+SZ;
let L=P.filter(p=>p.is_pano&&p.R&&MT[p.sequence.slice(0,5)]&&(GR=='all'||GR.split(',').includes(String(p.merge_cc)))&&(AL=='-'||align.poses[p.id]));
if(align.poses){const kept=[];L=L.filter(p=>{const c=align.poses[p.id].c;const n=kept.filter(k=>Math.hypot(k[0]-c[0],k[1]-c[1])<.3).length;kept.push(c);return n<2})}   // the car stood still for many photos: two of each are enough
fs.rmSync(OUT,{recursive:true,force:true});for(const d of['images','masks','sparse/0','tmp'])fs.mkdirSync(OUT+'/'+d,{recursive:true});
for(const[k,m]of Object.entries(MT)){const b=Buffer.alloc(720*360);for(let y=0;y<360;y++)for(let x=0;x<720;x++)b[y*720+x]=y<at(m,x)?255:0;fs.writeFileSync(`${OUT}/tmp/${k}.pgm`,Buffer.concat([Buffer.from('P5\n720 360\n255\n'),b]))}
const V=[];for(let y=0;y<360;y+=60)V.push([y>180?y-360:y,4]);for(const y of[30,120,210,300])V.push([y>180?y-360:y,52]);   // around, and up at roofs and trees
const run=a=>new Promise(r=>{const c=spawn('ffmpeg',['-y','-v','error',...a],{stdio:['ignore','ignore','inherit']});c.on('close',r)});
const r=Math.PI/180,im=[];let id=1;
const q=M=>{const t=M[0][0]+M[1][1]+M[2][2];let w,x,y,z,s;if(t>0){s=Math.sqrt(t+1)*2;w=s/4;x=(M[2][1]-M[1][2])/s;y=(M[0][2]-M[2][0])/s;z=(M[1][0]-M[0][1])/s}else if(M[0][0]>M[1][1]&&M[0][0]>M[2][2]){s=Math.sqrt(1+M[0][0]-M[1][1]-M[2][2])*2;w=(M[2][1]-M[1][2])/s;x=s/4;y=(M[0][1]+M[1][0])/s;z=(M[0][2]+M[2][0])/s}else if(M[1][1]>M[2][2]){s=Math.sqrt(1+M[1][1]-M[0][0]-M[2][2])*2;w=(M[0][2]-M[2][0])/s;x=(M[0][1]+M[1][0])/s;y=s/4;z=(M[1][2]+M[2][1])/s}else{s=Math.sqrt(1+M[2][2]-M[0][0]-M[1][1])*2;w=(M[1][0]-M[0][1])/s;x=(M[0][2]+M[2][0])/s;y=(M[1][2]+M[2][1])/s;z=s/4}return[w,x,y,z]};
export const pose=(p,a)=>{if(p.id&&a?.[p.id])return a[p.id];let c=[p.c[0]-X0,-(p.c[1]-Z0),p.c[2]],R=p.R;if(a?.t){const cs=Math.cos(a.yaw),sn=Math.sin(a.yaw);c=[cs*c[0]-sn*c[1]+a.t[0],sn*c[0]+cs*c[1]+a.t[1],c[2]+a.t[2]];R=mul(R,[[cs,sn,0],[-sn,cs,0],[0,0,1]])}return{R,c}};
const jobs=L.map(p=>async()=>{const{R,c}=pose(p,align.poses||null);const f=(o,src,ext,it)=>['-i',src,'-filter_complex',`${o}split=${V.length}`+V.map((_,i)=>`[s${i}]`).join('')+';'+V.map(([y,t],i)=>`[s${i}]v360=e:flat:h_fov=90:v_fov=90:yaw=${y}:pitch=${t}:w=${S}:h=${S}:interp=${it}[o${i}]`).join(';'),...V.flatMap((_,i)=>['-map',`[o${i}]`,'-frames:v','1',...(ext=='jpg'?['-q:v','2']:[]),`${OUT}/${ext=='jpg'?'images':'masks'}/${p.id}_${i}.${ext}`])];
  await run(f('',`${D}photos/${p.id}.jpg`,'jpg','cubic'));await run(f('scale=2880:1440,',`${OUT}/tmp/${p.sequence.slice(0,5)}.pgm`,'png','near'));
  V.forEach(([y,t],i)=>{const cy=Math.cos(y*r),sy=Math.sin(y*r),cp=Math.cos(t*r),sp=Math.sin(t*r),F=[cp*sy,-sp,cp*cy],X=[cy,0,-sy],Y=[F[1]*X[2]-F[2]*X[1],F[2]*X[0]-F[0]*X[2],F[0]*X[1]-F[1]*X[0]],M=mul([X,Y,F],R),tr=M.map(a=>-(a[0]*c[0]+a[1]*c[1]+a[2]*c[2]));im.push(`${id++} ${[...q(M),...tr].map(v=>v.toFixed(7)).join(' ')} 1 ${p.id}_${i}.jpg\n\n`)})});
await Promise.all([0,1,2,3,4,5].map(async()=>{while(jobs.length)await jobs.pop()()}));
fs.writeFileSync(OUT+'/sparse/0/cameras.txt',`1 PINHOLE ${S} ${S} ${S/2} ${S/2} ${S/2} ${S/2}\n`);fs.writeFileSync(OUT+'/sparse/0/images.txt',im.join(''));
import {toGame} from './lib.mjs';let pt=[],n=1;const add=(c,k)=>{if(Math.hypot(c[0],c[1])<130&&c[2]>-3&&c[2]<45)pt.push(`${n++} ${c.map(x=>x.toFixed(3)).join(' ')} ${k.map(x=>x|0).join(' ')} 0.5\n`)};
if(align.points)for(const q of align.points)add(q.slice(0,3),q.slice(3));for(const k of new Set(L.map(key))){const d=C[k.split('_')[0]],[rx,rz]=toGame(d.reference_lla.longitude,d.reference_lla.latitude);for(const v of Object.values(d.points))add([v.coordinates[0]+rx-X0,-(-v.coordinates[1]+rz-Z0),v.coordinates[2]],v.color)}
fs.writeFileSync(OUT+'/sparse/0/points3D.txt',pt.join(''));fs.rmSync(OUT+'/tmp',{recursive:true});console.log('panos',L.length,'views',im.length,'points',pt.length);
