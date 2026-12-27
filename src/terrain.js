// The hills. Heights every 20 m; between them the ground is flat triangles, exactly the ones that are drawn.
let h=null,X0=0,Z0=0,NX=0,NZ=0,S=20;
export async function loadHeights(grid,url='./heights.bin'){[X0,Z0,NX,NZ,S]=grid;const b=new Int16Array(await(await fetch(url)).arrayBuffer());h=new Float32Array(b.length);for(let i=0;i<b.length;i++)h[i]=b[i]/100}
export const node=(i,j)=>h[(j<0?0:j>=NZ?NZ-1:j)*NX+(i<0?0:i>=NX?NX-1:i)];
export function H(x,z){let u=(x-X0)/S,v=(z-Z0)/S;u=u<0?0:u>NX-1.001?NX-1.001:u;v=v<0?0:v>NZ-1.001?NZ-1.001:v;const i=u|0,j=v|0,k=j*NX+i;u-=i;v-=j;const a=h[k],b=h[k+1],c=h[k+NX],d=h[k+NX+1];
  return u+v<=1?a+(b-a)*u+(c-a)*v:d+(c-d)*(1-u)+(b-d)*(1-v)}
export const slope=(x,z)=>[(H(x+2,z)-H(x-2,z))/4,(H(x,z+2)-H(x,z-2))/4];
export const bounds=()=>({x0:X0,z0:Z0,x1:X0+(NX-1)*S,z1:Z0+(NZ-1)*S,S,NX,NZ});
