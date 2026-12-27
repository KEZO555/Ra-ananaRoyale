// Extruded-polygon collision world on a uniform grid. Heights of prisms are measured from the ground under them; the ground itself is terrain.js.
import {inPoly} from './util.js';
import {H} from './terrain.js';
const C=10,NONE=[];
export class Physics{
  constructor({x0,z0,x1,z1},lim){this.x0=x0;this.z0=z0;this.lim=lim;this.nx=Math.ceil((x1-x0)/C)+2;this.nz=Math.ceil((z1-z0)/C)+2;this.cells=new Array(this.nx*this.nz).fill(null);this.stamp=0;this.count=0}
  ix(x){return Math.max(0,Math.min(this.nx-1,Math.floor((x-this.x0)/C)+1))} iz(z){return Math.max(0,Math.min(this.nz-1,Math.floor((z-this.z0)/C)+1))}
  add(p,y0,y1,extra){let a=1e9,b=1e9,c=-1e9,d=-1e9;for(const[x,z]of p){a=Math.min(a,x);b=Math.min(b,z);c=Math.max(c,x);d=Math.max(d,z)}
    const o={p,y0,y1,x0:a,z0:b,x1:c,z1:d,s:0,hc:H((a+c)/2,(b+d)/2),...extra};this.count++;for(let j=this.iz(b-.6);j<=this.iz(d+.6);j++)for(let i=this.ix(a-.6);i<=this.ix(c+.6);i++)(this.cells[j*this.nx+i]??=[]).push(o);return o}
  remove(o){this.count--;for(let j=this.iz(o.z0-.6);j<=this.iz(o.z1+.6);j++)for(let i=this.ix(o.x0-.6);i<=this.ix(o.x1+.6);i++){const l=this.cells[j*this.nx+i],k=l?l.indexOf(o):-1;if(k>=0){l[k]=l[l.length-1];l.pop()}}}
  box(x,z,hw,hl,yaw,y0,y1,extra){const c=Math.cos(yaw),s=Math.sin(yaw);return this.add([[-hw,-hl],[hw,-hl],[hw,hl],[-hw,hl]].map(([a,b])=>[x+a*c+b*s,z-a*s+b*c]),y0,y1,extra)}
  near(x,z){return this.cells[this.iz(z)*this.nx+this.ix(x)]||NONE}
  top(o,x,z){if(!o.hip)return o.y1;let m=1e9;const p=o.p;for(let i=0,j=p.length-1;i<p.length;j=i++){const ex=p[i][0]-p[j][0],ez=p[i][1]-p[j][1];m=Math.min(m,Math.abs((x-p[j][0])*ez-(z-p[j][1])*ex)/Math.hypot(ex,ez))}return o.y1+m*o.hip}
  ground(x,z,y,step=.55){const b=H(x,z);let g=0;y-=b;for(const o of this.near(x,z)){if(x<o.x0||x>o.x1||z<o.z0||z>o.z1||o.y1<=g&&!o.hip)continue;if(!inPoly(o.p,x,z))continue;const t=this.top(o,x,z);if(t<=y+step&&t>g)g=t}return g+b}
  // push a vertical cylinder out of every prism it overlaps
  resolve(pos,r,h,step=.5){let hit=false;for(let k=0;k<3;k++){let moved=false;const y=pos.y-H(pos.x,pos.z);for(const o of this.near(pos.x,pos.z)){
      if(pos.x<o.x0-r||pos.x>o.x1+r||pos.z<o.z0-r||pos.z>o.z1+r||o.y0>y+h)continue;if(this.top(o,pos.x,pos.z)<=y+step)continue;
      const p=o.p,ins=inPoly(p,pos.x,pos.z);let bd=1e9,bx=0,bz=0;for(let i=0,j=p.length-1;i<p.length;j=i++){const ax=p[j][0],az=p[j][1],dx=p[i][0]-ax,dz=p[i][1]-az,l=dx*dx+dz*dz;let t=((pos.x-ax)*dx+(pos.z-az)*dz)/l;t=t<0?0:t>1?1:t;const qx=ax+dx*t,qz=az+dz*t,d=Math.hypot(pos.x-qx,pos.z-qz);if(d<bd){bd=d;bx=qx;bz=qz}}
      if(!ins&&bd>=r)continue;const m=bd||1e-4,s=ins?-(r+bd)/m:(r-bd)/m;pos.x+=(pos.x-bx)*s;pos.z+=(pos.z-bz)*s;moved=hit=true}
    if(!moved)break}
    const L=this.lim;pos.x=Math.max(L.x0,Math.min(L.x1,pos.x));pos.z=Math.max(L.z0,Math.min(L.z1,pos.z));return hit}
  // returns {t,nx,ny,nz,o} or null; d must be normalised
  ray(ox,oy,oz,dx,dy,dz,max){const st=++this.stamp;let best=max,n=null,obj=null;
    const L=Math.hypot(dx,dz)||1e-9;let i=this.ix(ox),j=this.iz(oz);const si=dx>0?1:-1,sj=dz>0?1:-1,bx=k=>(k-1)*C+this.x0,bz=k=>(k-1)*C+this.z0;
    let tx=dx?(bx(i+(dx>0?1:0))-ox)/dx:1e9,tz=dz?(bz(j+(dz>0?1:0))-oz)/dz:1e9,t0=0,f0=oy-H(ox,oz);const ddx=Math.abs(C/dx),ddz=Math.abs(C/dz);
    for(let g=0;g<700;g++){const tn=Math.min(tx,tz);
      for(const o of this.cells[j*this.nx+i]||NONE){if(o.s===st)continue;o.s=st;const p=o.p;
        for(let a=0,b=p.length-1;a<p.length;b=a++){const ax=p[b][0],az=p[b][1],ex=p[a][0]-ax,ez=p[a][1]-az,den=dx*ez-dz*ex;if(Math.abs(den)<1e-9)continue;const t=((ax-ox)*ez-(az-oz)*ex)/den,u=((ax-ox)*dz-(az-oz)*dx)/den;if(t>1e-3&&t<best&&u>=0&&u<=1){const y=oy+dy*t-H(ox+dx*t,oz+dz*t);if(y>=o.y0&&y<=o.y1){best=t;const l=Math.hypot(ex,ez);let nx=ez/l,nz=-ex/l;if(nx*dx+nz*dz>0){nx=-nx;nz=-nz}n=[nx,0,nz];obj=o}}}
        if(dy<0){let t=(o.y1+o.hc-oy)/dy;t=(o.y1+H(ox+dx*t,oz+dz*t)-oy)/dy;if(t>1e-3&&t<best&&inPoly(p,ox+dx*t,oz+dz*t)){best=t;n=[0,1,0];obj=o}}}
      // the ground itself, cell by cell
      const t1=Math.min(tn,best),f1=oy+dy*t1-H(ox+dx*t1,oz+dz*t1);if(f1<0&&f0>=0){let a=t0,b=t1;for(let k=0;k<12;k++){const m=(a+b)/2;if(oy+dy*m-H(ox+dx*m,oz+dz*m)<0)b=m;else a=m}if(a<best){best=a;n=[0,1,0];obj=null}break}t0=t1;f0=f1;
      if(tn>=best)break;if(tx<tz){i+=si;tx+=ddx}else{j+=sj;tz+=ddz}if(i<0||j<0||i>=this.nx||j>=this.nz)break}
    return n&&{t:best,nx:n[0],ny:n[1],nz:n[2],o:obj}}
  los(a,b){const dx=b.x-a.x,dy=b.y-a.y,dz=b.z-a.z,l=Math.hypot(dx,dy,dz);if(l<.01)return true;return!this.ray(a.x,a.y,a.z,dx/l,dy/l,dz/l,l-.1)}
}
