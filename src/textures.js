// Facades, shopfronts and signs are drawn at load time; ground, wall and roof surfaces are CC0 scans from Poly Haven.
import * as THREE from 'three';
import {rng,clamp,lerp} from './util.js';
const G=256,table=new Float32Array(G*G);{const r=rng(7);for(let i=0;i<G*G;i++)table[i]=r()}
// tileable value noise, period p
function vn(x,y,p){const xi=Math.floor(x),yi=Math.floor(y);let fx=x-xi,fy=y-yi;fx=fx*fx*(3-2*fx);fy=fy*fy*(3-2*fy);
  const x0=((xi%p)+p)%p,y0=((yi%p)+p)%p,x1=(x0+1)%p,y1=(y0+1)%p;
  const a=table[y0*G+x0],b=table[y0*G+x1],c=table[y1*G+x0],d=table[y1*G+x1];return a+(b-a)*fx+(c-a+(a-b-c+d)*fx)*fy}
export function fbm(u,v,f,o=4){let s=0,a=.5,n=0;for(let i=0;i<o&&f<=G;i++){s+=a*vn(u*f,v*f,f);n+=a;a*=.5;f*=2}return s/n}
let aniso=8;export const setAniso=a=>aniso=a;
function tex(c,srgb){const t=new THREE.CanvasTexture(c);t.wrapS=t.wrapT=THREE.RepeatWrapping;t.anisotropy=aniso;if(srgb)t.colorSpace=THREE.SRGBColorSpace;return t}
function cv(w,h=w){const c=document.createElement('canvas');c.width=w;c.height=h;return[c,c.getContext('2d',{willReadFrequently:true})]}
export function normalFrom(H,w,h,k){const [c,g]=cv(w,h),im=g.createImageData(w,h),d=im.data;
  for(let y=0;y<h;y++){const yu=((y+h-1)%h)*w,yd=((y+1)%h)*w,y0=y*w;for(let x=0;x<w;x++){
    const dx=(H[y0+(x+w-1)%w]-H[y0+(x+1)%w])*k,dy=(H[yd+x]-H[yu+x])*k,l=1/Math.sqrt(dx*dx+dy*dy+1),i=(y0+x)*4;
    d[i]=(dx*l*.5+.5)*255;d[i+1]=(dy*l*.5+.5)*255;d[i+2]=(l*.5+.5)*255;d[i+3]=255}}
  g.putImageData(im,0,0);return tex(c)}
// fn(u,v,o): o.r,o.g,o.b (0..1 sRGB), o.h height, o.q roughness
export function pbr(size,k,fn){const [c,g]=cv(size),[c2,g2]=cv(size),A=g.createImageData(size,size),R=g2.createImageData(size,size),H=new Float32Array(size*size),o={r:0,g:0,b:0,h:0,q:1};
  for(let y=0,i=0;y<size;y++)for(let x=0;x<size;x++,i++){o.q=.9;fn(x/size,y/size,o);const j=i*4;
    A.data[j]=o.r*255;A.data[j+1]=o.g*255;A.data[j+2]=o.b*255;A.data[j+3]=255;R.data[j]=255;R.data[j+1]=o.q*255;R.data[j+2]=0;R.data[j+3]=255;H[i]=o.h}
  g.putImageData(A,0,0);g2.putImageData(R,0,0);const rm=tex(c2);return{map:tex(c,true),normalMap:normalFrom(H,size,size,k),roughnessMap:rm}}
const grey=(o,v,t=[1,1,1])=>{o.r=clamp(v*t[0]);o.g=clamp(v*t[1]);o.b=clamp(v*t[2])};

const TL=new THREE.TextureLoader();
export async function scanned(name){const f=async(k,srgb)=>{const t=await TL.loadAsync(`./assets/tex/${name}_${k}.webp`);t.wrapS=t.wrapT=THREE.RepeatWrapping;t.anisotropy=aniso;if(srgb)t.colorSpace=THREE.SRGBColorSpace;return t};
  const[map,normalMap,arm]=await Promise.all([f('Diffuse',true),f('nor_gl'),f('arm')]);return{map,normalMap,roughnessMap:arm,aoMap:arm}}
export async function scans(){const n=['asphalt','paver','grass','plaster','plaster2','stone','gardenwall','tiles','roof','bark','palm'],r=await Promise.all(n.map(scanned));return Object.fromEntries(n.map((k,i)=>[k,r[i]]))}
export function groundTextures(){
  const plaster=pbr(512,1.6,(u,v,o)=>{const a=fbm(u,v,4,4),b=fbm(u,v,128,2);grey(o,.88+(a-.5)*.05+(b-.5)*.05,[1,.99,.965]);o.h=b;o.q=.92});
  return{plaster}}

// Facades: a 4x4 grid of bays (one bay = one window module, one storey tall).
export function facade(seed,style){const S=2048,C=S/4,r=rng(seed);const [a,g]=cv(S),[h,q]=cv(S),[m,n]=cv(S);
  const all=(x,y,w,hh,col,ht,rm)=>{g.fillStyle=col;g.fillRect(x,y,w,hh);if(ht!=null){q.fillStyle=`rgb(${ht},${ht},${ht})`;q.fillRect(x,y,w,hh)}if(rm){n.fillStyle=`rgb(255,${rm[0]},${rm[1]})`;n.fillRect(x,y,w,hh)}};
  all(0,0,S,S,'#e9e4d8',150,[228,0]);
  if(style===1){// stone cladding
    const rh=C/8;for(let y=0;y<32;y++)for(let x=-1;x<17;x++){const w=C/4,ox=(y%2)*w/2,s=205+r()*38|0;all(x*w+ox+1.5,y*rh+1.5,w-3,rh-3,`rgb(${s},${s*.955|0},${s*.86|0})`,150+r()*12|0,[215+r()*25|0,0])}}
  for(let i=0;i<26000;i++){const s=r()*.07;g.fillStyle=r()<.5?`rgba(60,50,35,${s})`:`rgba(255,255,255,${s*1.6})`;g.fillRect(r()*S,r()*S,1+r()*4,1+r()*4)}
  for(let cy=0;cy<4;cy++){
    if(style!==1)all(0,cy*C+C-10,S,8,'#d8d2c4',132,[230,0]);
    for(let cx=0;cx<4;cx++){const x=cx*C,y=cy*C,t=r();
      if(style===2){// ribbon glazing: offices
        all(x+8,y+110,C-16,300,'#23282b',60,[90,120]);for(let k=0;k<3;k++){const px=x+16+k*((C-32)/3),pw=(C-32)/3-8;const gr=g.createLinearGradient(px,y+118,px+pw,y+402);gr.addColorStop(0,'#9fb1bb');gr.addColorStop(.5,'#5f717b');gr.addColorStop(1,'#46565f');g.fillStyle=gr;g.fillRect(px,y+118,pw,284);
          n.fillStyle='rgb(255,18,205)';n.fillRect(px,y+118,pw,284);if(r()<.35){const bh=60+r()*200;all(px,y+118,pw,bh,'#b9b7ad',62,[150,0])}}
        all(x,y+412,C,12,'#bdb9ae',190,[200,0]);continue}
      const door=t<.22,ww=door?350:(t<.55?310:t<.85?240:140),wh=door?392:(t>.9?130:262),wx=x+(C-ww)/2,wy=door?y+C-wh-14:y+130;
      // shutter box, frame, glass
      all(wx-14,wy-14,ww+28,wh+(door?14:28),'#cfcabd',168,[210,0]);all(wx,wy,ww,wh,'#e6e6e2',95,[120,60]);
      const panes=ww>180?2:1;for(let k=0;k<panes;k++){const px=wx+10+k*(ww/panes),pw=ww/panes-20,py=wy+10,ph=wh-20;const gr=g.createLinearGradient(px,py,px+pw,py+ph);const b0=.75+r()*.5,cc=(a,b,c)=>`rgb(${a*b0|0},${b*b0|0},${c*b0|0})`;gr.addColorStop(0,cc(150,166,178));gr.addColorStop(.5,cc(84,98,108));gr.addColorStop(1,cc(52,62,68));g.fillStyle=gr;g.fillRect(px,py,pw,ph);
        q.fillStyle='rgb(60,60,60)';q.fillRect(px,py,pw,ph);n.fillStyle='rgb(255,16,205)';n.fillRect(px,py,pw,ph);
        // curtains behind the glass, in folds
        if(r()<.62){const cw=pw*(.28+r()*.45),x0=(k+(panes==1))%2?px+pw-cw:px,h0=[38,34,28,205][r()*4|0],l0=62+r()*22;for(let i=0;i<cw;i+=7){g.fillStyle=`hsl(${h0},16%,${l0-14*Math.abs(Math.sin(i*.16))}%)`;g.fillRect(x0+i,py,7,ph)}n.fillStyle='rgb(255,60,60)';n.fillRect(x0,py,cw,ph)}
        // the frame throws a shadow on the glass
        const sg=g.createLinearGradient(0,py,0,py+46);sg.addColorStop(0,'rgba(8,10,12,.75)');sg.addColorStop(1,'rgba(8,10,12,0)');g.fillStyle=sg;g.fillRect(px,py,pw,46);const sl=g.createLinearGradient(px,0,px+22,0);sl.addColorStop(0,'rgba(8,10,12,.6)');sl.addColorStop(1,'rgba(8,10,12,0)');g.fillStyle=sl;g.fillRect(px,py,22,ph)}
      // roller shutter (tris), partly lowered
      const sh=r()<.3?1:r()<.55?.2+r()*.5:.07,H=(wh-8)*sh;for(let k=0;k<H;k+=11){const s=208+r()*14|0;all(wx+4,wy+4+k,ww-8,9,`rgb(${s},${s-3},${s-12})`,112,[150,0]);all(wx+4,wy+13+k,ww-8,2,'#8e8a80',84,[200,0])}
      if(!door)all(wx-22,wy+wh+10,ww+44,16,'#d9d4c8',225,[205,0]);
      // rain streaks under the sill
      for(let k=0;k<9;k++){const sx=wx-18+r()*(ww+36),L=40+r()*120,gr=g.createLinearGradient(0,wy+wh+26,0,wy+wh+26+L);gr.addColorStop(0,'rgba(70,60,45,.17)');gr.addColorStop(1,'rgba(70,60,45,0)');g.fillStyle=gr;if(!door)g.fillRect(sx,wy+wh+26,2+r()*7,L)}
    }}
  return finish(a,h,m,S,S,5)}
function finish(a,h,m,w,hh,k){const d=h.getContext('2d').getImageData(0,0,w,hh).data,H=new Float32Array(w*hh);for(let i=0;i<H.length;i++)H[i]=d[i*4]/50;const rm=tex(m);return{map:tex(a,true),normalMap:normalFrom(H,w,hh,k*.5),roughnessMap:rm,metalnessMap:rm}}
export function shopfronts(){const S=2048,[a,g]=cv(S),[h,q]=cv(S),[m,n]=cv(S),[e,f]=cv(S),r=rng(33),C=S/4;f.fillStyle='#000';f.fillRect(0,0,S,S);
  const all=(x,y,w,hh,col,ht,rm)=>{g.fillStyle=col;g.fillRect(x,y,w,hh);q.fillStyle=`rgb(${ht},${ht},${ht})`;q.fillRect(x,y,w,hh);n.fillStyle=`rgb(255,${rm[0]},${rm[1]})`;n.fillRect(x,y,w,hh)};
  const cols=['#8d2f22','#1d4a43','#23344f','#c08a2b','#2f2b28','#6a3553','#35592f','#a4482a'];
  Array.from({length:16},(_,i)=>i).forEach(i=>{const x=(i%4)*C,y=(i>>2)*C,c=cols[(i*3+(i>>2))%8];all(x,y,C,C,'#d5cfc2',150,[220,0]);
    all(x+18,y+128,C-36,C-128,'#26282a',80,[90,140]);
    for(let k=0;k<3;k++){const pw=(C-36)/3-10,px=x+23+k*((C-36)/3);const gr=g.createLinearGradient(px,y+136,px,y+C);gr.addColorStop(0,'#6b5c40');gr.addColorStop(.5,'#3a3830');gr.addColorStop(1,'#1f2326');g.fillStyle=gr;g.fillRect(px,y+136,pw,C-160);
      for(let j=0;j<16;j++){g.fillStyle=`hsla(${20+r()*50+(r()<.2?170:0)},${6+r()*18}%,${26+r()*38}%,.5)`;const bw=8+r()*28,bh=10+r()*46,row=230+((j%3)*85);g.fillRect(px+4+r()*(pw-bw-8),y+row+46-bh,bw,bh)}
      for(let j=0;j<3;j++){g.fillStyle='rgba(20,18,15,.7)';g.fillRect(px,y+276+j*85,pw,5)}
      n.fillStyle='rgb(255,12,90)';n.fillRect(px,y+136,pw,C-160);q.fillStyle='rgb(60,60,60)';q.fillRect(px,y+136,pw,C-160);
      const ge=f.createLinearGradient(0,y+136,0,y+C);ge.addColorStop(0,'#5a3f1c');ge.addColorStop(1,'#0a0704');f.fillStyle=ge;f.fillRect(px,y+136,pw,C-160)}
    if(i%4==2){for(let k=0;k<C-140;k+=15){const s=150+r()*16|0;all(x+20,y+134+k,C-40,12,`rgb(${s},${s-3},${s-9})`,120,[120,120]);all(x+20,y+146+k,C-40,3,'#5e5b55',80,[200,0])}f.fillStyle='#000';f.fillRect(x+18,y+128,C-36,C-128)}
    all(x+10,y+26,C-20,96,c,215,[110,20]);
  });
  return{...finish(a,h,m,S,S,4),emissiveMap:tex(e,true)}}
export function leafCard(kind){const S=512,[c,g]=cv(S),r=rng(kind==='palm'?3:9);g.clearRect(0,0,S,S);
  if(kind==='palm'){g.lineCap='round';for(let i=0;i<120;i++){const y=S-10-i*4.1,L=(S*.47)*Math.sin(clamp(.12+i/125)*Math.PI*.96);for(const s of[-1,1]){g.strokeStyle=`rgb(${70+r()*40},${98+r()*45},${42+r()*18})`;g.lineWidth=4.5;g.beginPath();g.moveTo(S/2,y);g.quadraticCurveTo(S/2+s*L*.6,y-26,S/2+s*L,y+8+r()*20);g.stroke()}}g.strokeStyle='#8d8a4e';g.lineWidth=9;g.beginPath();g.moveTo(S/2,S);g.lineTo(S/2,14);g.stroke()}
  else{for(let i=0;i<330;i++){const A=r()*6.283,R=Math.sqrt(r())*S*.42,x=S/2+Math.cos(A)*R,y=S/2+Math.sin(A)*R,l=20+r()*20,s=.55+r()*.65;g.save();g.translate(x,y);g.rotate(r()*6.283);g.fillStyle=`rgb(${74*s+18|0},${104*s+22|0},${44*s+8|0})`;g.beginPath();g.moveTo(-l,0);g.quadraticCurveTo(0,-l*.52,l,0);g.quadraticCurveTo(0,l*.52,-l,0);g.fill();g.strokeStyle='rgba(190,205,130,.25)';g.lineWidth=1.5;g.beginPath();g.moveTo(-l,0);g.lineTo(l,0);g.stroke();g.restore()}}
  // bleed colour under transparent texels to avoid dark fringes in mips
  const im=g.getImageData(0,0,S,S),d=im.data;for(let i=0;i<d.length;i+=4)if(d[i+3]<8){d[i]=68;d[i+1]=92;d[i+2]=40;d[i+3]=1}g.putImageData(im,0,0);
  const t=tex(c,true);t.wrapS=t.wrapT=THREE.ClampToEdgeWrapping;return t}
// Street plates in the city's real style: white rounded plate, dark frame, Hebrew over English
export function signAtlas(names,en={},k=1){const W=3072,H=3072,cw=384,ch=192,[c,g]=cv(W*k,H*k);g.scale(k,k);names.slice(0,128).forEach((s,i)=>{const x=(i%8)*cw,y=(i>>3)*ch,rr=(m,r,col)=>{g.beginPath();g.roundRect(x+m,y+m,cw-2*m,ch-2*m,r);g.fillStyle=col;g.fill()};rr(3,44,'#23272b');rr(15,34,'#f3f2ec');
    g.textAlign='center';g.textBaseline='middle';g.fillStyle='#15181b';g.direction='rtl';const e=en[s];g.font='800 58px "Arial Hebrew",Arial,sans-serif';g.fillText((s.startsWith('כיכר')||s.startsWith('סמטת')||s.startsWith('מדרחוב')?'':'רח׳ ')+s,x+cw/2,y+(e?76:100),cw-52);if(e){g.direction='ltr';g.font='700 34px Arial,sans-serif';g.fillText(e.toUpperCase()+(/Place|Alley/.test(e)?'':' ST.'),x+cw/2,y+138,cw-60)}});return tex(c,true)}
// One atlas for every real name in the map: shops, institutions, parks. Plain lettering, no logos.
export const NA={W:3072,H:4096,cw:512,ch:96,cols:6,max:252};
export function nameAtlas(items,k=1){const{W,H,cw,ch,cols,max}=NA,[c,g]=cv(W*k,H*k);g.scale(k,k);g.fillStyle='#777';g.fillRect(0,0,W,H);items.slice(0,max).forEach((q,i)=>{const x=(i%cols)*cw,y=(i/cols|0)*ch;g.fillStyle=q.bg;g.fillRect(x,y,cw,ch);const gr=g.createLinearGradient(0,y,0,y+ch);gr.addColorStop(0,'rgba(255,255,255,.12)');gr.addColorStop(.15,'rgba(255,255,255,0)');gr.addColorStop(1,'rgba(0,0,0,.16)');g.fillStyle=gr;g.fillRect(x,y,cw,ch);
    g.fillStyle=q.fg;g.textAlign='center';g.textBaseline='middle';g.direction=/[֐-׿]/.test(q.n)?'rtl':'ltr';g.font=`800 ${q.n.length>20?46:60}px "Arial Hebrew","Helvetica Neue",Arial,sans-serif`;g.fillText(q.n,x+cw/2,y+ch/2+4,cw-36)});return tex(c,true)}
export function numberAtlas(list){const S=1024,C=64,[c,g]=cv(S);list.slice(0,256).forEach((s,i)=>{const x=(i%16)*C,y=(i>>4)*C;g.fillStyle='#e9efe9';g.fillRect(x,y,C,C);g.fillStyle='#17613f';g.fillRect(x+3,y+3,C-6,C-6);g.fillStyle='#fff';g.textAlign='center';g.textBaseline='middle';g.font='700 38px Arial,sans-serif';g.fillText(s,x+C/2,y+C/2+2,C-12)});return tex(c,true)}
export function brick(){const S=512,r=rng(21),[a,g]=cv(S),H=new Float32Array(S*S).fill(.8);g.fillStyle='#b9b6ac';g.fillRect(0,0,S,S);const bh=S/14,bw=S/4;for(let y=0;y<14;y++)for(let x=-1;x<5;x++){const v=226+r()*22|0,X=x*bw+(y%2)*bw/2;g.fillStyle=`rgb(${v},${v-2},${v-8})`;g.fillRect(X+1.5,y*bh+1.5,bw-3,bh-3)}const d=g.getImageData(0,0,S,S).data;for(let i=0;i<H.length;i++)H[i]=d[i*4]/255;return{map:tex(a,true),normalMap:normalFrom(H,S,S,3)}}
export function ashlar(){const S=1024,r=rng(77),[a,g]=cv(S);g.fillStyle='#b9ae9a';g.fillRect(0,0,S,S);const H=new Float32Array(S*S).fill(.5),n=8,bh=S/n;for(let y=0;y<n;y++){let x=-r()*160;while(x<S){const w=170+r()*150,v=222+r()*24|0;g.fillStyle=`rgb(${v},${v-7-r()*5|0},${v-22-r()*9|0})`;g.fillRect(x+1,y*bh+1.5,w-2,bh-3);x+=w}}
  for(let i=0;i<30000;i++){const s=r()*.06;g.fillStyle=r()<.5?`rgba(110,90,60,${s})`:`rgba(255,255,255,${s})`;g.fillRect(r()*S,r()*S,1+r()*5,1+r()*2)}const d=g.getImageData(0,0,S,S).data;for(let i=0;i<H.length;i++)H[i]=d[i*4]/255*.6;return{map:tex(a,true),normalMap:normalFrom(H,S,S,1.6)}}
export function label(text,{w=1024,h=128,color='#1b1c1d',bg=null,font=92,weight=800}={}){const[c,g]=cv(w,h);if(bg){g.fillStyle=bg;g.fillRect(0,0,w,h)}else{const k=new THREE.Color(color);g.fillStyle=`rgba(${k.r*255|0},${k.g*255|0},${k.b*255|0},.004)`;g.fillRect(0,0,w,h)}g.fillStyle=color;g.textAlign='center';g.textBaseline='middle';g.direction='rtl';g.font=`${weight} ${font}px "Arial Hebrew",Arial,sans-serif`;g.fillText(text,w/2,h/2+6,w-10);const t=tex(c,true);t.wrapS=t.wrapT=THREE.ClampToEdgeWrapping;return t}
export function dial(){const S=512,[c,g]=cv(S),C=S/2;g.fillStyle='#e9e7e0';g.fillRect(0,0,S,S);const o=(r,f)=>{g.beginPath();g.arc(C,C,r,0,7);g.fillStyle=f;g.fill()};o(236,'#20332c');o(150,'#6d2128');o(62,'#20332c');for(let i=0;i<12;i++){const a=i*Math.PI/6;g.beginPath();g.arc(C+Math.sin(a)*196,C-Math.cos(a)*196,i%3?20:27,0,7);g.fillStyle='#ece9df';g.fill()}g.strokeStyle='#f6f4ee';g.lineCap='round';for(const[a,l,w]of[[2.2,120,18],[1.75,190,12]]){g.lineWidth=w;g.beginPath();g.moveTo(C,C);g.lineTo(C+Math.sin(a)*l,C-Math.cos(a)*l);g.stroke()}return tex(c,true)}
