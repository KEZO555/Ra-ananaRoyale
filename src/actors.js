import * as THREE from 'three';
import {paint,merge} from './kit.js';
import {GUNS} from './weapons.js';
import {Soldier} from './chars.js';
import {clamp,lerp,damp,angDiff} from './util.js';
const V=THREE.Vector3;
export const chuteGeo=(()=>{const g=new THREE.SphereGeometry(3.4,28,10,0,6.2832,0,.95).scale(1,.72,.72),p=g.attributes.position,c=new Float32Array(p.count*3);for(let i=0;i<p.count;i++){const s=Math.floor((Math.atan2(p.getZ(i),p.getX(i))+3.15)/.785)%2;c.set(s?[.85,.84,.8]:[.05,.2,.55],i*3)}g.setAttribute('color',new THREE.BufferAttribute(c,3));const l=[];for(let i=0;i<8;i++){const a=i*.785,x=Math.cos(a)*2.75,z=Math.sin(a)*2,q=new THREE.CylinderGeometry(.012,.012,1,4),L=Math.hypot(x,2.6,z);q.scale(1,L,1).translate(0,L/2,0).applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new V(0,1,0),new V(x,2.6,z).normalize()));l.push(paint(q.translate(0,-1.2,0),'#ddd'))}return merge([g,...l])})();
export const chuteMat=new THREE.MeshStandardMaterial({vertexColors:true,side:THREE.DoubleSide,roughness:.8});
const NAMES='אורי,נועם,איתי,עומר,יונתן,דניאל,גיא,רועי,שיר,מאיה,טל,עדי,ליאור,נטע,אלון,בר,ים,שחר,עידו,יובל,רוני,אסף,דור,הדר,גל,ניר,תום,אביב,סתיו,לירן,אמיר,יעל,רון,מיכל,איתמר,תמר,עמית,הילה,יואב,שני,אריאל,קרן,בן,מור,אייל,ענת,דני,רותם,נדב,לי,גלעד,אורן,דנה,שקד,ארז,חן,עופר,נגה,ליאם,צליל,אגם,אדם,איה,איילת,אלה,אריק,גפן,דרור,הראל,זהר,זיו,חגי,טליה,יאיר,יהלי,יעלה,ירדן,כרמל,לביא,ליה,מאור,מיקה,מתן,נגב,נורית,נווה,סהר,סיון,עלמה,עמרי,עפרי,פלג,צור,קשת,רביב,רז,רימון,שגיא,שירה,תבור'.split(',');
export class Bot{
  constructor(G,i){this.G=G;this.i=i;this.name=NAMES[i%NAMES.length];this.s=new Soldier(G.scene,i,chuteGeo,chuteMat);this.pos=new V();this.vel=new V();this.yaw=Math.random()*6;this.pitch=0;this.hp=100;this.armor=Math.random()<.5?50:0;this.alive=true;this.kills=0;this.setGun(['pistol','smg','rifle','smg','rifle','shotgun','lmg','dmr'][Math.random()*8|0]);this.path=[];this.think=Math.random()*.3;this.tgt=null;this.seen=0;this.react=0;this.cool=0;this.burst=0;this.strafe=1;this.st=0;this.stuck=0;this.jam=0;this.last=new V();this.skill=.65+Math.random()*.6;this.lastHit=-9;this.zone=0}
  setGun(k){this.k=k;this.gun=GUNS[k];this.ammo=this.gun.mag;this.s.arm(k)}
  eye(){return new V(this.pos.x,this.pos.y+(this.crouch?1.05:1.6),this.pos.z)}
  drop(x,z,y){this.pos.set(x,y,z);this.mode='drop';this.s.chute.visible=true}
  go(x,z){const W=this.G.W;this.path=W.path(W.nearest(this.pos.x,this.pos.z),W.nearest(x,z)).slice();this.off=(Math.random()-.5)*5}
  update(dt){const G=this.G,W=G.W,P=this.pos,far=P.distanceToSquared(G.cam.position)>62500;
    // far away: ten times a second is enough
    if(far&&this.alive){this.acc=(this.acc||0)+dt;if(this.acc<.1)return;dt=Math.min(.15,this.acc);this.acc=0}
    if(!this.alive){this.s.pose(dt,{speed:0});this.t-=dt;if(this.t<0&&this.s.root.visible)this.s.root.visible=false;return}
    if(this.mode=='drop'){const g=W.ph.ground(P.x,P.z,P.y,1);P.y-=dt*(P.y-g>70?30:6.5);this.s.chute.visible=P.y-g<72&&P.y>g+.5;if(P.y<=g){P.y=g;this.mode='';this.s.chute.visible=false}this.place();this.s.pose(dt,{speed:0,fly:1},P.distanceTo(G.cam.position));return}
    this.think-=dt;if(this.think<0){this.think=.22+Math.random()*.16;this.sense()}
    let mx=0,mz=0,sp=0,aim=false;const T=this.tgt;
    if(T&&T.alive){const e=T.eye(),me=this.eye(),dx=e.x-me.x,dz=e.z-me.z,d=Math.hypot(dx,dz)||.01;const ty=Math.atan2(-dx,-dz);this.yaw+=clamp(angDiff(this.yaw,ty),-dt*5.5,dt*5.5);this.pitch=damp(this.pitch,Math.atan2(e.y-.25-me.y,d),9,dt);aim=true;this.st-=dt;if(this.st<0){this.st=.5+Math.random()*1.3;this.strafe=[-1,1,0][Math.random()*3|0];this.crouch=d>18&&Math.random()<.35}
      const ideal=this.k=='shotgun'?9:this.k=='sniper'?70:this.k=='dmr'?45:24,f=d>ideal*1.5?.8:d<ideal*.5?-.6:0,c=dx/d,s=dz/d;mx=c*f-s*this.strafe*.8;mz=s*f+c*this.strafe*.8;sp=this.crouch?1.3:2.6;
      if(this.vis){this.react-=dt;if(this.react<0&&Math.abs(angDiff(this.yaw,ty))<.2)this.shoot(dt,T,d)}else if(G.t-this.seen>2.5){this.tgt=null;this.go(T.pos.x,T.pos.z)}
    }else{this.crouch=false;const z=G.zone,out=Math.hypot(P.x-z.x,P.z-z.z)>z.r-6;const nout=Math.hypot(P.x-z.nx,P.z-z.nz)>z.nr*.85;
      if((out||nout)&&this.zone!=z.i+(out?.5:0)){this.zone=z.i+(out?.5:0);const a=Math.random()*6.28,q=z.nr*.6*Math.sqrt(Math.random());this.go(z.nx+Math.cos(a)*q,z.nz+Math.sin(a)*q)}
      else if(!this.path.length&&(this.wait=(this.wait??1)-dt)<0){this.wait=Math.random()*5;const a=Math.random()*6.28,q=Math.min(z.nr*.8,130)*Math.sqrt(Math.random()),near=z.nr>90;this.go((near?P.x:z.nx)+Math.cos(a)*q,(near?P.z:z.nz)+Math.sin(a)*q)}
      const n=this.path[0];if(n){const nx=this.path[1],L=nx?Math.hypot(nx.x-n.x,nx.z-n.z)||1:1,o=this.off,tx=n.x+(nx?-(nx.z-n.z)/L*o:0),tz=n.z+(nx?(nx.x-n.x)/L*o:0),dx=tx-P.x,dz=tz-P.z,d=Math.hypot(dx,dz);if(d<2.2)this.path.shift();else{mx=dx/d;mz=dz/d;sp=out||nout&&z.r<600||G.t<(this.rush||0)?6.6:4.6;this.yaw+=clamp(angDiff(this.yaw,Math.atan2(-dx,-dz)),-dt*5,dt*5)}}
      this.pitch=damp(this.pitch,0,5,dt);if(this.ammo<this.gun.mag&&!this.rl)this.rl=this.gun.rel}
    if(this.rl>0&&(this.rl-=dt)<=0){this.rl=0;this.ammo=this.gun.mag}
    this.vel.x=damp(this.vel.x,mx*sp,8,dt);this.vel.z=damp(this.vel.z,mz*sp,8,dt);P.x+=this.vel.x*dt;P.z+=this.vel.z*dt;for(const o of G.all)if(o!==this&&o.alive&&!o.mode){const ax=P.x-o.pos.x,az=P.z-o.pos.z,q=ax*ax+az*az;if(q<.6&&Math.abs(P.y-o.pos.y)<1.6){const l=Math.sqrt(q);if(l<.01){P.x+=Math.random()-.5;P.z+=Math.random()-.5}else{const k=(.775-l)/l*.5;P.x+=ax*k;P.z+=az*k}}}W.ph.resolve(P,.36,1.75);const g=W.ph.ground(P.x,P.z,P.y);if(P.y>g+.05){this.vel.y-=17*dt;P.y=Math.max(g,P.y+this.vel.y*dt)}else{P.y=damp(P.y,g,18,dt);this.vel.y=0}
    if(!far)this.tread(dt);
    this.stuck+=dt;if(this.stuck>1.1){if(sp>3&&P.distanceTo(this.last)<.7){if(++this.jam>4&&P.distanceTo(G.cam.position)>45){const n=W.nodes[W.nearest(P.x,P.z)];P.set(n.x,n.y,n.z);this.path=[];this.zone=-1;this.jam=0}this.off=(Math.random()-.5)*7;if(this.path.length>1&&Math.random()<.5)this.path.shift();P.x+=(Math.random()-.5)*.8;P.z+=(Math.random()-.5)*.8;}else if(sp>3)this.jam=0;this.last.copy(P);this.stuck=0}
    this.place();const D=P.distanceTo(G.cam.position);this.s.root.visible=D<520;if(D<200)this.s.pose(dt,{speed:Math.hypot(this.vel.x,this.vel.z),rel:angDiff(this.yaw,Math.atan2(-this.vel.x,-this.vel.z)),crouch:this.crouch,aim,pitch:this.pitch,reload:this.rl>0?1-this.rl/this.gun.rel:0},D)}
  // footsteps the player can hear: position, and how long ago
  tread(dt){const v=Math.hypot(this.vel.x,this.vel.z);this.ft=(this.ft||0)+v*dt;if(this.ft>2.1){this.ft=0;const d=this.pos.distanceTo(this.G.player.pos);if(!this.crouch&&v>1.5&&d<34){this.trod=this.G.t;if(d<30)this.G.sound3('step',this.pos,v>5)}}}
  place(){this.s.root.position.copy(this.pos);this.s.root.rotation.y=this.yaw}
  sense(){const G=this.G,me=this.eye();if(this.tgt&&this.tgt.alive){const e=this.tgt.eye();if(e.distanceTo(me)<110&&G.W.ph.los(me,e)){this.vis=true;this.seen=G.t;return}this.vis=false}
    const z0=G.zone.i==0;let b=null,m=this.k=='sniper'?120:this.k=='dmr'?95:72;for(const o of G.all){if(o===this||!o.alive||o.mode)continue;const dx=o.pos.x-me.x,dz=o.pos.z-me.z,d=Math.hypot(dx,dz);if(d>m||!o.isP&&d>(z0?30:48))continue;const an=Math.abs(angDiff(this.yaw,Math.atan2(-dx,-dz)));if(o.isP&&G.t<(G.grace||0))continue;const loud=G.t-(o.loud??-9)<1.2;if(an>1.25&&d>7&&!loud&&this.by!==o)continue;if(G.W.ph.los(me,o.eye())){m=d;b=o}}
    if(b){if(b!==this.tgt){this.react=(.35+Math.random()*.5+m*.006)/this.skill}this.tgt=b;this.vis=true;this.seen=G.t}else if(!this.tgt?.alive)this.tgt=null}
  shoot(dt,T,d){this.cool-=dt;if(this.cool>0||this.rl>0)return;if(this.ammo<=0){this.rl=this.gun.rel;return}const g=this.gun,G=this.G;this.ammo--;this.loud=G.t;this.s.kick=1;this.burst++;this.cool=60/g.rpm*(g.auto?1:1.5);if(this.burst>4+Math.random()*5){this.burst=0;this.cool+=.35+Math.random()*.7}
    const me=this.eye(),e=T.eye(),dir=new V(e.x-me.x,e.y-.3-me.y,e.z-me.z).normalize(),mz=me.clone().addScaledVector(dir,.8);mz.y-=.12;const pl=T===G.player,mv=Math.hypot(T.vel.x,T.vel.z);let p=(.5-d/190)*this.skill*(mv>5?.5:mv>2?.72:1)*(T.crouch?.85:1);if(this.k=='sniper')p=.42;if(this.k=='shotgun')p*=d<14?1.5:.25;const hit=Math.random()<clamp(p,.04,.8);
    const end=hit?e.clone():e.clone().add(new V((Math.random()-.5)*2.6,(Math.random()-.3)*1.7,(Math.random()-.5)*2.6));const q=end.clone().sub(mz).normalize(),far=G.cam.position.distanceTo(mz);
    if(far<260){G.fx.muzzle(mz);G.sound3('shot',mz,g.snd);const h=G.W.ph.ray(mz.x,mz.y,mz.z,q.x,q.y,q.z,hit?d+1:200),to=h?new V(mz.x+q.x*h.t,mz.y+q.y*h.t,mz.z+q.z*h.t):mz.clone().addScaledVector(q,hit?d:180);if(Math.random()<.7)G.fx.tracer(mz,to);if(h&&!hit)G.fx.impact(to.x,to.y,to.z,h);if(pl&&!hit)G.audio.whiz(Math.random()*2-1)}
    if(hit){const base=(this.k=='shotgun'?55*clamp(1.4-d/16,.1,1):g.dmg)*(pl?.5*G.diff:.15);G.damage(T,base*(Math.random()<.1?1.5:1),this)}}
}
