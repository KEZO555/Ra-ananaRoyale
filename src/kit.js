// Building blocks shared by the city, the landmarks and the weapons: a mesh builder, cars, trees.
import * as THREE from 'three';
import {mergeGeometries,toCreasedNormals} from 'three/addons/utils/BufferGeometryUtils.js';
import {rng,clamp,lerp} from './util.js';
const V=THREE.Vector3;
export class Builder{constructor(){this.p=[];this.n=[];this.u=[];this.c=[]}
  tri(a,b,c,n,ua,ub,uc,col){this.p.push(...a,...b,...c);this.n.push(...n,...n,...n);this.u.push(...ua,...ub,...uc);this.c.push(...col,...col,...col)}
  // a,b bottom; c,d top (a->d, b->c). u runs right-to-left so text reads correctly from outside
  quad(a,b,c,d,n,u0,u1,v0,v1,col){this.tri(a,d,b,n,[u1,v0],[u1,v1],[u0,v0],col);this.tri(b,d,c,n,[u0,v0],[u1,v1],[u0,v1],col)}
  box(x,y,z,hx,hy,hz,yaw,col,s=.6){const c=Math.cos(yaw),q=Math.sin(yaw),P=(a,b,d)=>[x+a*hx*c+d*hz*q,y+b*hy,z-a*hx*q+d*hz*c],N=(a,d)=>[a*c+d*q,0,-a*q+d*c];
    for(const[a,d,w]of[[0,1,hx],[0,-1,hx],[1,0,hz],[-1,0,hz]]){const A=d?P(d,-1,d):P(a,-1,-a),B=d?P(-d,-1,d):P(a,-1,a),n=N(a,d);const C=[B[0],B[1]+2*hy,B[2]],D=[A[0],A[1]+2*hy,A[2]];this.quad(A,B,C,D,n,0,w*2*s,0,hy*2*s,col)}
    const a=P(-1,1,-1),b=P(1,1,-1),e=P(1,1,1),f=P(-1,1,1);this.tri(a,f,b,[0,1,0],[0,0],[0,hz*2*s],[hx*2*s,0],col);this.tri(b,f,e,[0,1,0],[hx*2*s,0],[0,hz*2*s],[hx*2*s,hz*2*s],col);
    if(y-hy>.5){const a=P(-1,-1,-1),b=P(1,-1,-1),e=P(1,-1,1),f=P(-1,-1,1);this.tri(a,b,f,[0,-1,0],[0,0],[1,0],[0,1],col);this.tri(b,e,f,[0,-1,0],[1,0],[1,1],[0,1],col)}}
  // lift: every corner is raised by the ground height under it, so what is built flat follows the hills
  geo(H){const P=H?this.p.slice():this.p,gy=H&&new Float32Array(P.length/3).map((_,i)=>P[i*3+1]+1);if(H)for(let i=0;i<P.length;i+=3)P[i+1]+=H(P[i],P[i+2]);const g=new THREE.BufferGeometry();for(const[k,a,s]of[['position',P,3],['normal',this.n,3],['uv',this.u,2],['color',this.c,3]])g.setAttribute(k,new THREE.Float32BufferAttribute(a,s));if(gy)g.setAttribute('gy',new THREE.BufferAttribute(gy,1));return g}}
export const paint=(g,hex)=>{const c=new THREE.Color(hex),n=g.attributes.position.count,a=new Float32Array(n*3);for(let i=0;i<n;i++)a.set([c.r,c.g,c.b],i*3);g.setAttribute('color',new THREE.BufferAttribute(a,3));return g.index?g.toNonIndexed():g};
export const merge=l=>mergeGeometries(l.map(g=>{const q=g.index?g.toNonIndexed():g;for(const k of Object.keys(q.attributes))if(!['position','normal','uv','color'].includes(k))q.deleteAttribute(k);return q}));
export const hexc=h=>{const c=new THREE.Color(h);return[c.r,c.g,c.b]};

export const at=(g,x,y,z,rx=0,ry=0,rz=0)=>g.applyMatrix4(new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(rx,ry,rz)).setPosition(x,y,z));
const CAR=[// belt-line and roof profiles [z,y]; 0 saloon, 1 SUV, 2 van
  {hood:[[-2.2,.62],[-2.12,.74],[-1.7,.83],[-1.0,.93],[1.45,.98],[1.75,.99],[2.08,.96],[2.18,.8]],roof:[[-1.05,.92],[-.28,1.36],[.2,1.43],[.8,1.4],[1.72,.98]],R:.36,b:.24,d:[-.62,.28,1.02]},
  {hood:[[-2.14,.72],[-2.08,.88],[-1.7,.97],[-1.0,1.04],[1.8,1.08],[2.06,1.05],[2.14,.85]],roof:[[-1.05,1.03],[-.35,1.56],[.2,1.64],[1.55,1.6],[2.02,1.08]],R:.4,b:.3,d:[-.62,.28,1.02]},
  {hood:[[-2.18,.7],[-2.1,.86],[-1.75,.98],[-1.3,1.06],[2.0,1.12],[2.14,1.08],[2.18,.8]],roof:[[-1.4,1.05],[-.55,1.76],[0,1.84],[1.95,1.82],[2.1,1.1]],R:.38,b:.26,d:[-.7,.32,1.3]}];
const lin=(P,z)=>{if(z<=P[0][0])return P[0][1];for(let i=1;i<P.length;i++)if(z<=P[i][0]){const t=(z-P[i-1][0])/(P[i][0]-P[i-1][0]);return lerp(P[i-1][1],P[i][1],t)}return P[P.length-1][1]};
function shell(zs,sec,col){// open cross-sections (left sill to right sill) skinned along z, capped front and back, creased normals
  const p=[],c=[],K=sec(zs[0]).length,add=(a,b,d,h)=>{p.push(...a,...b,...d);for(let i=0;i<3;i++)c.push(...h)};
  const S=zs.map(z=>sec(z).map(([x,y])=>[x,y,z]));for(let j=0;j<S.length-1;j++)for(let i=0;i<K-1;i++){const a=S[j][i],b=S[j][i+1],d=S[j+1][i],e=S[j+1][i+1],h=hexc(col((a[1]+b[1]+d[1]+e[1])/4,(a[2]+d[2])/2));add(a,d,b,h);add(b,d,e,h)}
  for(const[j,f]of[[0,1],[S.length-1,0]])for(let i=1;i<K-1;i++){const h=hexc(col((S[j][i][1]+S[j][i+1][1])/2,zs[j]));f?add(S[j][0],S[j][i],S[j][i+1],h):add(S[j][0],S[j][i+1],S[j][i],h)}
  let g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(p,3));g=toCreasedNormals(g,.62);g.setAttribute('uv',new THREE.Float32BufferAttribute(new Float32Array(p.length/3*2),2));g.setAttribute('color',new THREE.Float32BufferAttribute(c,3));return g}
export function carParts(kind){const C=CAR[kind],W=.9,wz=[-1.34,1.36],Ra=C.R+.055,box=(x,y,z,w,h,d,c,rx=0,ry=0)=>paint(at(new THREE.BoxGeometry(w,h,d),x,y,z,rx,ry),c),ball=(x,y,z,a,b,d,c)=>paint(at(new THREE.SphereGeometry(1,14,10).scale(a,b,d),x,y,z),c);
  const wide=z=>W*(1-.25*Math.max(0,(-z-1.45)/.75)**2.4-.13*Math.max(0,(z-1.6)/.58)**2),sill=z=>{let y=C.b+(Math.abs(z)>2?(Math.abs(z)-2)*.5:0);for(const c of wz){const d=Math.abs(z-c);if(d<Ra)y=Math.max(y,C.R+Math.sqrt(Ra*Ra-d*d))}return y};
  const side=z=>{const t=lin(C.hood,z),b=Math.min(sill(z),t-.08),w=wide(z),H=t-C.b;return[[.95,0],[.985,.12],[1,.3],[1.005,.52],[1.0,.66],[.972,.72],[.965,.9],[.93,.975]].map(([x,h])=>[x*w,Math.max(b,C.b+h*H)])};
  const sec=z=>{const s=side(z),t=lin(C.hood,z),w=wide(z);return[...s.map(([x,y])=>[-x,y]),[-w*.8,t+.005],[-w*.4,t+.03],[w*.4,t+.03],[w*.8,t+.005],...s.reverse()]};
  const zs=[];const z0=C.hood[0][0],z1=C.hood[C.hood.length-1][0];for(let z=z0;z<z1-.001;z+=.045)zs.push(z);zs.push(z1);const dark=C.b+(kind==1?.17:.075);
  const body=[shell(zs,sec,y=>y<dark?'#17181a':'#ffffff')],gl=[],det=[];
  // cabin
  const rf=C.roof,top=Math.max(...rf.map(r=>r[1])),belt=rf[0][1]-.04,gx=y=>lerp(.8,.6,clamp((y-belt)/(top-belt))),gz=[];for(let i=0;i<rf.length-1;i++)for(let k=0;k<4;k++)gz.push(lerp(rf[i][0],rf[i+1][0],k/4));gz.push(rf[rf.length-1][0]);
  gl.push(shell(gz,z=>{const t=lin(rf,z),x=gx(t);return[[-.8,belt-.05],[-x,t],[-x*.5,t+.018],[x*.5,t+.018],[x,t],[.8,belt-.05]]},()=>'#0b0f12'));
  const a=rf[1][0],b=rf[rf.length-2][0],rz=[];for(let k=0;k<=8;k++)rz.push(lerp(a-.03,b+.03,k/8));body.push(shell(rz,z=>{const t=lin(rf,z),x=gx(t)+.012;return[[-x,t-.03],[-x,t+.012],[-x*.5,t+.036],[x*.5,t+.036],[x,t+.012],[x,t-.03]]},()=>'#ffffff'));
  for(const s of[-1,1]){const line=(P,r)=>{for(let i=0;i<P.length-1;i++){const A=new V(...P[i]),B=new V(...P[i+1]),L=A.distanceTo(B),g=new THREE.CylinderGeometry(r,r,L+r,6);g.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new V(0,1,0),B.clone().sub(A).normalize()));g.translate(...A.add(B).multiplyScalar(.5).toArray());body.push(paint(g,'#ffffff'))}},on=z=>{const t=lin(rf,z);return[s*gx(t),t,z]},l=rf.length-1;
    line([[s*.8,belt-.02,rf[0][0]-.02],...rf.slice(1,l).map(r=>on(r[0])),[s*.8,belt-.02,rf[l][0]+.02]],.032);
    for(const z of C.d.slice(1)){const t=on(z);det.push(paint(at(new THREE.BoxGeometry(.02,t[1]-belt+.02,.075),s*(.8+gx(t[1]))/2,(t[1]+belt)/2,z,0,0,s*Math.atan2(.8-gx(t[1]),t[1]-belt)),'#0a0b0c'))}
    // panel gaps, handles, mirror
    for(const z of C.d){const p=side(z),q=p.map(([x,y])=>[s*(x+.003),y]);for(let i=0;i<q.length-1;i++){const h=Math.hypot(q[i+1][0]-q[i][0],q[i+1][1]-q[i][1]);if(h<.01)continue;det.push(paint(at(new THREE.BoxGeometry(.004,h,.009),(q[i][0]+q[i+1][0])/2,(q[i][1]+q[i+1][1])/2,z,0,0,-Math.atan2(q[i+1][0]-q[i][0],q[i+1][1]-q[i][1])),'#050505'))}}
    for(const z of C.d.slice(1)){const t=lin(C.hood,z);body.push(box(s*.893,t-.12,z-.14,.03,.026,.15,'#ffffff'))}
    const my=lin(C.hood,-.7);body.push(ball(s*1.0,my+.1,-.72,.1,.07,.055,'#ffffff'));det.push(box(s*.9,my+.05,-.7,.12,.025,.04,'#0a0b0c'));
    // lights
    const fy=C.hood[0][1]-.005,ry=lin(C.hood,2.04)-.16,fz=z0+.07;det.push(at(ball(0,0,0,.21,.062,.1,'#10131a'),s*.54,fy,fz,0,-s*.38),at(ball(0,0,0,.165,.042,.1,'#f4f7fb'),s*.55,fy,fz-.012,0,-s*.38),ball(s*.63,ry,2.07,.17,.07,.1,'#8f0d0b'));
    for(const z of wz){const X=s*.79,y=C.R,r=C.R,q=C.R*.68,pr=[[q*.98,-.1],[r*.9,-.112],[r*.985,-.09],[r,-.05],[r,.05],[r*.985,.09],[r*.9,.112],[q*.98,.1]].map(p=>new THREE.Vector2(...p));const put=(g,c)=>det.push(paint(g.applyMatrix4(new THREE.Matrix4().makeRotationZ(-s*Math.PI/2)).translate(X,y,z),c));
      put(new THREE.LatheGeometry(pr,28),'#131313');put(new THREE.CylinderGeometry(q,q,.06,28),'#191a1c');put(new THREE.TorusGeometry(q*.965,.014,6,28).rotateX(Math.PI/2).translate(0,.1,0),'#b9bcc0');put(new THREE.CylinderGeometry(.055,.06,.04,12).translate(0,.085,0),'#aeb1b5');
      for(let k=0;k<5;k++)for(const o of[-.12,.12])put(new THREE.BoxGeometry(q*.92,.026,.032).translate(q*.5,.082,0).rotateY(k*Math.PI*.4+o),'#aeb1b5');det.push(paint(at(new THREE.CylinderGeometry(Ra-.002,Ra-.002,.42,24,1,true).scale(1,1,-1),s*.66,C.R,z,0,0,Math.PI/2),'#040404'))}}
  for(const z of wz)det.push(box(0,C.R+Ra*.98-(C.R+Ra*.98-C.b)/2,z,1.0,C.R+Ra*.98-C.b,Ra*1.98,'#040404'));
  const F=z0-.004,by=C.b+.2;det.push(box(0,by+.26,F+.02,.6,.12,.05,'#0b0c0e'),box(0,C.b+.12,F+.05,1.15,.13,.08,'#0b0c0e'),box(0,by+.13,F,.5,.11,.02,'#e0b21c'),box(0,C.hood[C.hood.length-1][1]-.12,z1+.004,.5,.11,.02,'#e0b21c'),box(0,C.b+.12,z1-.01,1.2,.12,.06,'#111214'),ball(0,by+.27,F-.008,.05,.05,.012,'#c9ccd0'));
  for(let k=0;k<3;k++)det.push(box(0,by+.225+k*.035,F-.008,.58,.008,.01,'#7d8085'));
  return{body:merge(body),glass:merge(gl),det:merge(det)}}
export function leafBall(r,n,R,flat,size,up=0){const p=[],nn=[],u=[],c=[];const q=new THREE.Quaternion(),v=new V();for(let i=0;i<n;i++){const t=r()*6.283,y=r()*2-1,k=Math.sqrt(1-y*y),rad=R*(.62+.38*r());v.set(Math.cos(t)*k*rad,y*rad*flat,Math.sin(t)*k*rad);q.setFromEuler(new THREE.Euler(r()*6,r()*6,r()*6));const s=size*(.7+r()*.6),sh=.58+.42*clamp((y+1)/1.6);
    const cs=[[-1,-1],[1,-1],[1,1],[-1,1]].map(([a,b])=>new V(a*s,b*s,0).applyQuaternion(q).add(v));const N=v.clone().multiply(new V(1,1/flat,1)).normalize();N.y+=.25;N.normalize();for(const j of[0,1,2,0,2,3]){const w=cs[j];p.push(w.x,w.y+up,w.z);nn.push(N.x,N.y,N.z);u.push(j==1||j==2?1:0,j>1?1:0);c.push(sh,sh,sh)}}
  const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(p,3));g.setAttribute('normal',new THREE.Float32BufferAttribute(nn,3));g.setAttribute('uv',new THREE.Float32BufferAttribute(u,2));g.setAttribute('color',new THREE.Float32BufferAttribute(c,3));return g}
export function treeParts(){const r=rng(5),bark='#ffffff';const limb=(x,y,z,l,a,b)=>paint(at(new THREE.CylinderGeometry(.06,.13,l,6).translate(0,l/2,0),x,y,z,Math.sin(b)*a,0,-Math.cos(b)*a),bark);
  const broad=k=>{const H=k?2.6:3;const t=[paint(new THREE.CylinderGeometry(.15,.25,H,8).translate(0,H/2,0),bark)];const l=[leafBall(r,k?40:52,k?1.9:2.5,.72,.8,H+1.5)];for(let i=0;i<4;i++){const b=i*1.57+r();t.push(limb(0,H-.4,0,2,.65,b));const g=leafBall(r,k?13:17,k?1.05:1.4,.8,.7,H+1+r()*.8);g.translate(Math.cos(b)*(k?1.2:1.8),0,Math.sin(b)*(k?1.2:1.8));l.push(g)}return{trunk:merge(t),leaf:merge(l)}};
  const palmT=[],P=[],N=[],U=[],C=[];for(let i=0;i<9;i++)palmT.push(paint(new THREE.CylinderGeometry(.205,.235,.95,14).translate(0,.45+i*.9,0),'#ffffff'));
  for(let i=0;i<20;i++){const a=i*2.4,el=.9-i*.075,seg=5,L=3.2;let x=0,y=8.3,e=el;const pts=[[0,y]];for(let k=0;k<seg;k++){x+=Math.cos(e)*L/seg;y+=Math.sin(e)*L/seg;e-=.34;pts.push([x,y])}
    const c=Math.cos(a),s=Math.sin(a),w=.62;for(let k=0;k<seg;k++){const A=(j,q)=>[pts[j][0]*c-q*w*s,pts[j][1]-Math.abs(q)*.12,pts[j][0]*s+q*w*c],f=[[k,-1],[k,1],[k+1,1],[k,-1],[k+1,1],[k+1,-1]];for(const[j,q]of f){P.push(...A(j,q));N.push(c*.3,.93,s*.3);U.push(q*.5+.5,j/seg);const h=.75+.25*j/seg;C.push(h,h,h)}}}
  const pg=new THREE.BufferGeometry();pg.setAttribute('position',new THREE.Float32BufferAttribute(P,3));pg.setAttribute('normal',new THREE.Float32BufferAttribute(N,3));pg.setAttribute('uv',new THREE.Float32BufferAttribute(U,2));pg.setAttribute('color',new THREE.Float32BufferAttribute(C,3));
  const cy=[];for(let i=0;i<7;i++)cy.push(leafBall(r,11,.85*(1-i/8.5),1.1,.55,1.1+i*1.05));
  const bush=leafBall(r,16,.75,.7,.5,.55);
  return[broad(0),broad(1),{trunk:merge(palmT),leaf:pg,palm:1},{trunk:paint(new THREE.CylinderGeometry(.1,.16,1.6,6).translate(0,.6,0),bark),leaf:merge(cy)},{leaf:bush}]}
