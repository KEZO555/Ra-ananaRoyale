// Real blades of grass around the camera. Cells of 3 m are filled as the player walks; every blade stands where the ground picture shows grass.
import * as THREE from 'three';
const S=3,SET={low:null,med:[22,11,6],high:[42,14,7]};   // radius, tufts per square metre, blades per tuft
const fr=x=>x-Math.floor(x),h=(x,y)=>{let a=fr(x*.1031),b=fr(y*.1031),c=a;const d=a*(b+33.33)+b*(c+33.33)+c*(a+33.33);a+=d;b+=d;c+=d;return fr((a+b)*c)};
export const noise=(x,y)=>{const i=Math.floor(x),j=Math.floor(y);let u=x-i,v=y-j;u=u*u*(3-2*u);v=v*v*(3-2*v);const a=h(i,j),b=h(i+1,j),c=h(i,j+1),d=h(i+1,j+1);return a+(b-a)*u+(c-a+(a-b-c+d)*u)*v};
export function makeGrass({scene,H,slope,inB,roadAt,maskAt,wind,q}){const cf=SET[q];if(!cf)return{update(){}};const[R,D,B]=cf,K=Math.ceil(2*R/S)+1,N=Math.round(S*S*D);
  const p=[],n=[],c=[];for(let b=0;b<B;b++){const a=b*2.4,o=.02+.13*((b*.618)%1),x=Math.cos(a)*o,z=Math.sin(a)*o,t=a+1.1,w=.011,hh=.6+.4*((b*.37)%1),lx=Math.cos(a)*.42*hh,lz=Math.sin(a)*.42*hh,dx=Math.cos(t)*w,dz=Math.sin(t)*w;
    const A=[x-dx,0,z-dz],E=[x+dx,0,z+dz],F=[x+lx*.3-dx*.8,hh*.6,z+lz*.3-dz*.8],G=[x+lx*.3+dx*.8,hh*.6,z+lz*.3+dz*.8],T=[x+lx,hh,z+lz];for(const v of[A,E,F,F,E,G,F,G,T]){p.push(...v);n.push(0,1,0);const k=.5+.6*v[1];c.push(k,k,k)}}
  const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(p,3));g.setAttribute('normal',new THREE.Float32BufferAttribute(n,3));g.setAttribute('color',new THREE.Float32BufferAttribute(c,3));
  const mt=new THREE.MeshStandardMaterial({vertexColors:true,roughness:.9,side:THREE.DoubleSide,envMapIntensity:.6});mt.onBeforeCompile=s=>{s.uniforms.time=wind;s.vertexShader=s.vertexShader.replace('#include <common>','#include <common>\nuniform float time;').replace('#include <begin_vertex>',`#include <begin_vertex>
vec3 ip=instanceMatrix[3].xyz;float gw=sin(time*1.7+ip.x*.35+ip.z*.22)+.5*sin(time*3.9+ip.x*1.3);transformed.xz+=gw*.09*position.y*position.y;transformed*=1.-smoothstep(${(R*.62).toFixed(1)},${R.toFixed(1)},distance(ip.xz,cameraPosition.xz));`);
    s.fragmentShader=s.fragmentShader.replace('#include <normal_fragment_begin>','#include <normal_fragment_begin>\nnormal=normalize(vNormal);nonPerturbedNormal=normal;')};
  const m=new THREE.InstancedMesh(g,mt,K*K*N);m.frustumCulled=false;m.receiveShadow=true;m.instanceMatrix.setUsage(THREE.DynamicDrawUsage);m.instanceMatrix.array.fill(0);const col=new THREE.Color();m.setColorAt(0,col);m.name='grass';scene.add(m);
  const own=new Array(K*K).fill(''),o=new THREE.Object3D(),A=m.instanceMatrix.array,Cc=m.instanceColor.array,md=(a,b)=>((a%b)+b)%b;let ci=1e9,cj=0,todo=[];
  function fill(i,j,s){let k=s*N;for(let t=0;t<N;t++,k++){const x=(i+h(i*7+t,j*13))*S,z=(j+h(j*11+t*3,i*5+91))*S;let ok=0;const nn=noise(x*.12,z*.12)*.5+noise(x*.6,z*.6)*.3+noise(x*3,z*3)*.2,mk=maskAt(x,z);
      if(mk+(nn-.5)*.7>.47){const r=roadAt(x,z);ok=!(r.r&&r.d<r.r.sw+.12)&&!inB(x,z,.05)}
      if(ok){const lush=Math.min(1,Math.max(0,(mk-.55)/.4)),r=h(x*31,z*17);o.position.set(x,H(x,z)-.015,z);o.rotation.set(0,r*6.28,0);const e=(.1+.13*r)*(.75+nn*.8);o.scale.set(.6+e*1.6,e*1.35,.6+e*1.6);o.updateMatrix();o.matrix.toArray(A,k*16);const dry=Math.min(1,Math.max(0,.75-lush*.55+(r-.5)*.5));Cc[k*3]=.25+.25*dry;Cc[k*3+1]=.29+.14*dry;Cc[k*3+2]=.075+.07*dry}else A.fill(0,k*16,k*16+16)}
    m.instanceMatrix.addUpdateRange(s*N*16,N*16);m.instanceColor.addUpdateRange(s*N*3,N*3);m.instanceMatrix.needsUpdate=m.instanceColor.needsUpdate=true}
  return{mesh:m,update(p,high,max=4){m.visible=!high;if(high)return;const i=Math.floor(p.x/S),j=Math.floor(p.z/S);if(i!=ci||j!=cj){ci=i;cj=j;todo=[];const r=K>>1;for(let a=-r;a<K-r;a++)for(let b=-r;b<K-r;b++){const x=i+a,z=j+b,s=md(x,K)+md(z,K)*K;if(own[s]!=x+','+z&&a*a+b*b<=(R/S+1)**2)todo.push([a*a+b*b,x,z,s])}todo.sort((a,b)=>b[0]-a[0])}
      for(let n=0;n<max&&todo.length;n++){const[,x,z,s]=todo.pop();own[s]=x+','+z;fill(x,z,s)}}}}
