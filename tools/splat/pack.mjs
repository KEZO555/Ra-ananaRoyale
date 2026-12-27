// Turns a trained PLY into the game's file (SPZ) and fits the street's slope.  node tools/splat/pack.mjs <in.ply> <align.json> <out.spz> [box.json]
import fs from 'fs'; import zlib from 'zlib';
const [,,IN,AL,OUT,BOXF]=process.argv,b=fs.readFileSync(IN),e=b.indexOf('end_header\n')+11,hd=b.subarray(0,e).toString(),n=+hd.match(/element vertex (\d+)/)[1],pr=[...hd.matchAll(/property (\w+) (\S+)/g)].map(m=>m[2]),st=pr.length;
if([...hd.matchAll(/property (\w+) /g)].some(m=>m[1]!='float'))throw new Error('unexpected types');const F=new Float32Array(b.buffer.slice(b.byteOffset+e,b.byteOffset+e+n*st*4)),ix=Object.fromEntries(pr.map((p,i)=>[p,i]));
const rest=pr.filter(p=>p.startsWith('f_rest_')).length,deg=rest>=45?3:rest>=24?2:rest>=9?1:0,per=rest/3,g=(i,k)=>F[i*st+ix[k]],sig=x=>1/(1+Math.exp(-x));
const cams=Object.values(JSON.parse(fs.readFileSync(AL)).poses).map(p=>p.c);let keep=[];
for(let i=0;i<n;i++){const x=g(i,'x'),y=g(i,'y'),z=g(i,'z'),a=sig(g(i,'opacity')),s=Math.exp(Math.max(g(i,'scale_0'),g(i,'scale_1'),g(i,'scale_2'))),d=Math.hypot(x,y);if(!isFinite(x+y+z+a+s)||a<.02||d>2000)continue;
  if(d<60&&s>6)continue;                                                        // giant smears inside the street
  if(cams.some(c=>(x-c[0])**2+(y-c[1])**2+(z-c[2])**2<.55**2))continue;keep.push(i)}   // leftovers hugging the cameras
if(BOXF){const B=JSON.parse(fs.readFileSync(BOXF)),a=B.dir_deg*Math.PI/180,ca=Math.cos(a),sa=Math.sin(a);   // optional: keep only the photo area
  keep=keep.filter(i=>{const x=g(i,'x')-B.center[0],y=g(i,'y')-B.center[1],z=g(i,'z'),t=x*ca+y*sa,s=-x*sa+y*ca;return t>=B.along[0]&&t<=B.along[1]&&s>=B.across[0]&&s<=B.across[1]&&z>=B.z[0]&&z<=B.z[1]})}
// ground plane from solid splats low under the cameras
const G=[];for(const c of cams){const l=[];for(const i of keep){const d=Math.hypot(g(i,'x')-c[0],g(i,'y')-c[1]);if(d>2.5&&d<7&&g(i,'z')<c[2]-1.2&&g(i,'z')>c[2]-3.2&&sig(g(i,'opacity'))>.6)l.push(g(i,'z'))}if(l.length>50){l.sort((a,b)=>a-b);G.push([c[0],c[1],l[l.length>>1]])}}
let S=[[0,0,0,0],[0,0,0,0],[0,0,0,0]];for(const[x,y,z]of G){const r=[x,y,1];for(let i=0;i<3;i++){for(let j=0;j<3;j++)S[i][j]+=r[i]*r[j];S[i][3]+=r[i]*z}}for(let i=0;i<3;i++){const p=S[i][i];S[i]=S[i].map(v=>v/p);for(let j=0;j<3;j++)if(j!=i){const f=S[j][i];S[j]=S[j].map((v,k)=>v-f*S[i][k])}}
const N=keep.length,c8=v=>v<0?0:v>255?255:Math.round(v),FB=11,sh=[0,3,8,15][deg],P=Buffer.alloc(N*9),A=Buffer.alloc(N),C=Buffer.alloc(N*3),Z=Buffer.alloc(N*3),Q=Buffer.alloc(N*3),H=Buffer.alloc(N*sh*3);
keep.forEach((i,k)=>{['x','y','z'].forEach((p,j)=>{const v=Math.max(-8388608,Math.min(8388607,Math.round(g(i,p)*(1<<FB))));P[k*9+j*3]=v&255;P[k*9+j*3+1]=v>>8&255;P[k*9+j*3+2]=v>>16&255});A[k]=c8(sig(g(i,'opacity'))*255);for(let j=0;j<3;j++){C[k*3+j]=c8(g(i,'f_dc_'+j)*.15*255+127.5);Z[k*3+j]=c8((g(i,'scale_'+j)+10)*16)}
  let q=[1,2,3,0].map(j=>g(i,'rot_'+j));const l=Math.hypot(...q)*(q[3]<0?-1:1);for(let j=0;j<3;j++)Q[k*3+j]=c8(q[j]/l*127.5+127.5);for(let j=0;j<sh;j++)for(let c=0;c<3;c++)H[(k*sh+j)*3+c]=c8(F[i*st+ix.f_rest_0+c*per+j]*128+128)});
const h=Buffer.alloc(16);h.writeUInt32LE(0x5053474e,0);h.writeUInt32LE(2,4);h.writeUInt32LE(N,8);h[12]=deg;h[13]=FB;fs.mkdirSync(OUT.replace(/\/[^/]*$/,''),{recursive:true});fs.writeFileSync(OUT,zlib.gzipSync(Buffer.concat([h,P,A,C,Z,Q,H]),{level:6}));
fs.writeFileSync(OUT.replace(/\.\w+$/,'.json'),JSON.stringify({ground:[S[0][3],S[1][3],S[2][3]],splats:N,credit:'Mapillary: trigSkarim, CC BY-SA 4.0'}));console.log('splats',n,'->',N,'sh',deg,'MB',(fs.statSync(OUT).size/1e6).toFixed(1),'ground',S.map(r=>r[3].toFixed(4)),'from',G.length);
