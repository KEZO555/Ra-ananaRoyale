// Everything drawn over the picture: round map, big map, compass, neighbourhoods, weapons, numbers.
import * as THREE from 'three';
import {GUNS,RARE,EXTRAS,magOf,zoomOf} from './weapons.js';
import {H} from './terrain.js';
import {clamp,angDiff} from './util.js';
const $=i=>document.getElementById(i),V=THREE.Vector3,F='"Segoe UI","Arial Hebrew",Arial';
export function makeHud(G){const{W,cam,vm}=G,P=G.player,M=W.map,xs=$('x').children,mc=$('mm').getContext('2d'),cc=$('cmp').getContext('2d'),fm=$('fm').firstElementChild,old={};let T=0;
  const set=(i,h)=>{if(old[i]!==h){old[i]=h;$(i).innerHTML=h}},show=(i,v)=>$(i).classList.toggle('off',!v);
  const label=(c,t,x,y,px,a=1)=>{c.globalAlpha=a;c.font=`700 ${px}px ${F}`;c.textAlign='center';c.textBaseline='middle';c.direction='rtl';c.lineJoin='round';c.lineWidth=px*.28;c.strokeStyle='#12140eE0';c.strokeText(t,x,y);c.fillStyle='#fff';c.fillText(t,x,y);c.globalAlpha=1};
  // S: canvas size; the point px,pz is in the middle; k: pixels per metre
  function drawMap(c,S,px,pz,k,rot,whole){c.save();c.clearRect(0,0,S,S);c.translate(S/2,S/2);c.rotate(rot);const X=x=>(x-px)*k,Z=z=>(z-pz)*k;c.imageSmoothingQuality='high';
    if(whole||k<.8)c.drawImage(M.big,X(M.CX-M.HALF),Z(M.CZ-M.HALF),2*M.HALF*k,2*M.HALF*k);else{const a=M.around(px,pz);c.drawImage(a.canvas,X(a.x-a.size/2),Z(a.z-a.size/2),a.size*k,a.size*k)}
    const z=G.zone;if(!G.tour&&z){const ring=(x,y,r,s,w)=>{c.beginPath();c.arc(X(x),Z(y),Math.max(0,r*k),0,6.2832);c.strokeStyle=s;c.lineWidth=w;c.stroke()};c.beginPath();c.rect(-9e3,-9e3,18e3,18e3);c.arc(X(z.x),Z(z.z),Math.max(0,z.r*k),0,6.2832,true);c.fillStyle=whole?'rgba(60,18,10,.34)':'rgba(120,30,16,.38)';c.fill();ring(z.x,z.z,z.r,'#ffb02e',5);if(z.nr>0)ring(z.nx,z.nz,z.nr,'#fff',3.5)}
    const dot=(x,y,r,f)=>{c.fillStyle=f;c.strokeStyle='#12140e';c.lineWidth=2.5;c.beginPath();c.arc(X(x),Z(y),r,0,6.3);c.fill();c.stroke()},sq=(x,y,r,f)=>{c.save();c.translate(X(x),Z(y));c.rotate(-rot);c.fillStyle=f;c.strokeStyle='#12140e';c.lineWidth=2.5;c.beginPath();c.rect(-r,-r,2*r,2*r);c.fill();c.stroke();c.restore()};
    if(!whole)for(const l of G.loot)if(l.kind=='chest')sq(l.x,l.z,5.5,'#ffd23f');else if(l.kind=='bench')sq(l.x,l.z,5.5,'#5fb4ff');else if(l.kind=='ride')dot(l.x,l.z,6,'#7be36a');
    if(G.supply)sq(G.supply.x,G.supply.z,whole?9:8,'#ff8a5c');if(G.mark)dot(G.mark.x,G.mark.z,9,'#ffd23f');
    for(const b of G.bots)if(b.alive&&G.t-(b.loud??-9)<1.5&&Math.hypot(b.pos.x-P.pos.x,b.pos.z-P.pos.z)<150)dot(b.pos.x,b.pos.z,7,'#ff4a30');
    if(G.pl&&(P.mode=='plane'||G.state=='lobby')){const q=G.pl;c.setLineDash([16,11]);c.strokeStyle='#ffe9b0';c.lineWidth=5;c.beginPath();c.moveTo(X(q.x-q.d.x*1080),Z(q.z-q.d.z*1080));c.lineTo(X(q.x+q.d.x*1080),Z(q.z+q.d.z*1080));c.stroke();c.setLineDash([])}
    // names stay upright
    for(const h of M.names){const x=X(h.c[0]),y=Z(h.c[1]);if(!whole&&Math.hypot(x,y)>S*.46)continue;c.save();c.translate(x,y);c.rotate(-rot);label(c,h.n,0,0,whole?S*.0165:23);c.restore()}
    if(G.state!='lobby'){c.translate(X(P.pos.x),Z(P.pos.z));c.rotate(-P.yaw);c.fillStyle='#fff';c.strokeStyle='#14150f';c.lineWidth=4;c.beginPath();c.moveTo(0,-17);c.lineTo(12,13);c.lineTo(0,6);c.lineTo(-12,13);c.closePath();c.stroke();c.fill()}c.restore()}
  const big=()=>drawMap(fm.getContext('2d'),1500,M.CX,M.CZ,1500/(2*M.HALF),0,true);
  // a click on the big map marks the place
  fm.addEventListener('mousedown',e=>{const r=fm.getBoundingClientRect(),x=M.CX+((e.clientX-r.left)/r.width-.5)*2*M.HALF,z=M.CZ+((e.clientY-r.top)/r.height-.5)*2*M.HALF;G.mark=G.mark&&Math.hypot(G.mark.x-x,G.mark.z-z)<60?null:{x,y:H(x,z)+2,z}});
  const v=new V(),at=(x,y,z)=>{v.set(x,y,z).project(cam);return v.z<1?[(v.x*.5+.5)*innerWidth,(-v.y*.5+.5)*innerHeight]:null};
  function pin(id,p,t){const e=$(id);const s=p&&at(p.x,p.y,p.z);if(!s||s[0]<-60||s[0]>innerWidth+60||s[1]<-60||s[1]>innerHeight+60){e.classList.add('off');return}e.classList.remove('off');e.style.transform=`translate(${s[0].toFixed(1)}px,${s[1].toFixed(1)}px) translate(-50%,-100%)`;const h=t??Math.round(Math.hypot(p.x-P.pos.x,p.z-P.pos.z))+' מ׳';if(old[id]!==h){old[id]=h;e.lastElementChild.textContent=h}}
  const hn=M.names.map(h=>{const d=document.createElement('div');d.textContent=h.n;$('names').append(d);return d});
  const nums=Array.from({length:16},()=>{const d=document.createElement('div');d.style.opacity=0;$('nums').append(d);return{d,t:0}});let ni=0;
  function number(p,n,c=''){const e=nums[ni=(ni+1)%16];e.p=p.clone();e.t=.9;e.d.textContent=Math.round(n);e.d.className=c;e.ox=(Math.random()-.5)*50;e.d.style.opacity=1}
  // enemies on foot nearby: a pair of footprints on a ring, in the direction they come from; bigger and redder when close
  const sc=$('steps').getContext('2d');function steps(){sc.clearRect(0,0,640,640);if(P.mode||G.tour)return;for(const b of G.bots){const age=G.t-(b.trod??-9);if(!b.alive||age>.9)continue;const dx=b.pos.x-P.pos.x,dz=b.pos.z-P.pos.z,d=Math.hypot(dx,dz);if(d>36)continue;const a=-angDiff(P.yaw,Math.atan2(-dx,-dz)),k=1-d/36,s=1+k*.8;sc.save();sc.translate(320,320);sc.rotate(a);sc.translate(0,-250);sc.scale(s,s);sc.globalAlpha=(1-age/.9)*(.45+k*.55);sc.fillStyle=d<14?'#ff4a30':'#ffd23f';sc.strokeStyle='#12140ecc';sc.lineWidth=2.5;
      for(const e of[-1,1]){sc.beginPath();sc.ellipse(e*8,e*5-3,5,8,0,0,6.3);sc.moveTo(e*8+3.6,e*5+10);sc.ellipse(e*8,e*5+10,3.6,4.4,0,0,6.3);sc.stroke();sc.fill()}sc.beginPath();sc.arc(0,250/s,262/s,-Math.PI/2-.13*s,-Math.PI/2+.13*s);sc.lineWidth=5;sc.strokeStyle=sc.fillStyle;sc.stroke();sc.restore()}}
  function update(dt){const s=P.slots[P.cur],g=GUNS[s.k];T-=dt;const sp=vm.ads>.6||P.mode?-1:(g.pellets?g.spread:(g.hip||g.spread*3.2))*innerHeight*.62*(1+Math.hypot(P.vel.x,P.vel.z)*.1)*(1+P.bloom)*(P.on?1:1.8)*(P.crouch?.75:1)+3;
    for(let i=0;i<4;i++){const e=xs[i].style;if(sp<0||P.rl||g.scope||P.ride){e.display='none';continue}e.display='';const v=i<2;e.width=v?'2px':'10px';e.height=v?'10px':'2px';e.left=v?'-1px':(i==2?-sp-10:sp)+'px';e.top=v?(i==0?-sp-10:sp)+'px':'-1px'}
    if(P.hmT>0&&(P.hmT-=dt)<=0){$('hm').style.transition='opacity .15s';$('hm').style.opacity=0}if(P.dirT>0){P.dirT-=dt;$('dir').style.opacity=clamp(P.dirT);$('dir').style.transform=`rotate(${-angDiff(P.yaw,P.dir)}rad)`}
    for(const e of nums)if(e.t>0){e.t-=dt;const q=at(e.p.x,e.p.y+(.9-e.t)*.9,e.p.z);if(!q||e.t<=0){e.t=0;e.d.style.opacity=0;continue}e.d.style.transform=`translate(${(q[0]+e.ox).toFixed(1)}px,${q[1].toFixed(1)}px) translate(-50%,-50%)`;if(e.t<.3)e.d.style.opacity=0}
    show('pg',P.rl>0||P.use>0);if(P.rl||P.use)$('pg').firstChild.style.width=(P.rl?1-P.rl/g.rel:1-P.use/P.useT)*100+'%';
    // things in the world
    const air=!!P.mode;M.names.forEach((h,i)=>{const y=H(...h.c)+45,q=air&&at(h.c[0],y,h.c[1]),d=Math.hypot(h.c[0]-cam.position.x,h.c[1]-cam.position.z);const on=q&&d<2300&&q[0]>-80&&q[0]<innerWidth+80;hn[i].style.display=on?'':'none';if(on){hn[i].style.transform=`translate(${q[0].toFixed(1)}px,${q[1].toFixed(1)}px) translate(-50%,-50%)`;hn[i].style.opacity=clamp(1.5-d/1800,.35,1)}});
    pin('pinM',G.mark);pin('pinS',G.supply&&{x:G.supply.x,y:G.supply.y+3,z:G.supply.z});pin('pinG',!air&&!G.tour&&G.nearGun);
    if(T>0)return;T=1/30;
    drawMap(mc,440,P.pos.x,P.pos.z,air?.42:1.7,P.yaw);if(!$('fm').classList.contains('off'))big();
    steps();show('spd',!!P.ride);if(P.ride)set('spd',`<b>${Math.round(Math.abs(P.ride.v)*3.6)}</b> קמ״ש<br><kbd>E</kbd> ירידה`);
    cc.clearRect(0,0,840,68);cc.textAlign='center';cc.textBaseline='alphabetic';const h=((-P.yaw*180/Math.PI)%360+360)%360,N={0:'צפון',45:'צפ־מז',90:'מזרח',135:'דר־מז',180:'דרום',225:'דר־מע',270:'מערב',315:'צפ־מע'};cc.strokeStyle='#000b';cc.lineWidth=4;
    for(let a=0;a<360;a+=15){let d=((a-h+540)%360)-180;if(Math.abs(d)>72)continue;const x=420+d*5.6;cc.globalAlpha=1-Math.abs(d)/76;cc.fillStyle='#fff';cc.fillRect(x-1,0,2,N[a]?16:9);cc.font=(N[a]?'700 28px ':'600 21px ')+F;const t=N[a]||a,y=N[a]?46:34;cc.strokeText(t,x,y);cc.fillText(t,x,y)}cc.globalAlpha=1;cc.fillStyle='#ffb02e';cc.fillRect(418,0,4,22);
    const z=G.zone,o=Math.hypot(P.pos.x-z.x,P.pos.z-z.z)>z.r,m=Math.max(0,z.left)|0,mt=`${m/60|0}:${String(m%60).padStart(2,'0')}`;set('st',G.hood||'');set('sn',(w=>w&&w!=G.hood?w:'')(W.street(P.pos.x,P.pos.z)));$('zn').classList.toggle('bad',o&&!air);set('zn',o&&!air?`מחוץ לאזור הבטוח, ${Math.round(Math.hypot(P.pos.x-z.x,P.pos.z-z.z)-z.r)} מ׳`:z.phase=='end'?'':`${z.phase=='wait'?'האזור מצטמצם בעוד':'האזור נסגר'} ${mt}`);
    set('kc',''+(P.kills||0));set('ac',''+G.all.filter(a=>a.alive).length);$('hb').style.width=P.hp+'%';$('hb').style.background=P.hp<35?'#ff4a30':'#e9e4d4';set('hn',''+Math.ceil(P.hp));$('hn').style.color='#fff';[...$('ar').children].forEach((e,i)=>e.firstChild.style.width=clamp((P.armor-i*50)/50)*100+'%');set('cash','$'+P.money);set('it',`<span>ריפוי<b>${P.meds}</b><kbd>H</kbd></span><span>פלטות<b>${P.plates}</b><kbd>T</kbd></span><span>רימונים<b>${P.nades}</b><kbd>G</kbd></span>`);
    const X=Object.keys(s.x||{}).map(k=>EXTRAS[k].n).join(', ');set('am',air?'':`<div><span class="n">${s.ammo}</span><span class="r">/ ${P.res[g.ammo]}</span></div><div class="g" style="color:${RARE[s.rar].c}">${g.n}, ${g.type}</div><div class="xs">${X||'&nbsp;'}</div><div class="row">${P.slots.map((q,i)=>`<div class="sl${i==P.cur?' on':''}" style="border-color:${q?RARE[q.rar].c:'#555'}">${q?`<img src="./assets/ui/${q.k}.webp" alt="">`:''}<kbd>${i+1}</kbd></div>`).join('')}</div>`)}
  return{update,number,big,drawMap,lobby(){drawMap($('lm').getContext('2d'),1500,M.CX,M.CZ,1500/(2*M.HALF),0,true)}}}
