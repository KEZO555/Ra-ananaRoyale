// The maps on the screen: the whole city with its neighbourhoods, and a sharp piece around the player for the round map. Drawn from the city's own data.
const HUES=[[198,150,70],[92,140,96],[86,126,168],[168,96,84],[142,112,164],[96,152,150],[178,134,110],[128,140,72]];
export function cityMap(D,blds,marks){
  const[CX,CZ,,,HALF]=D.frame,N=D.hoodN,S=2*HALF/N,grid=Uint8Array.from(D.hoodGrid,c=>parseInt(c,36)),names=D.hoods;
  const at=(x,z)=>{const i=Math.floor((x-CX+HALF)/S),j=Math.floor((z-CZ+HALF)/S);return i<0||j<0||i>=N||j>=N?0:grid[j*N+i]};
  const hood=(x,z)=>{const k=at(x,z);return k?names[k-1].n:''};
  const col=(k,a)=>{const h=HUES[(names[k-1].hue||0)%HUES.length];return`rgba(${h[0]},${h[1]},${h[2]},${a})`};
  // things by place, for the round map
  const Q=240,cell=new Map(),put=(k,x0,z0,x1,z1,o)=>{for(let i=Math.floor(x0/Q);i<=Math.floor(x1/Q);i++)for(let j=Math.floor(z0/Q);j<=Math.floor(z1/Q);j++){const id=i*1000+j;let c=cell.get(id);if(!c)cell.set(id,c={r:[],b:[],a:[]});c[k].push(o)}},ext=p=>{let a=1e9,b=1e9,c=-1e9,d=-1e9;for(const q of p){a=Math.min(a,q[0]);b=Math.min(b,q[1]);c=Math.max(c,q[0]);d=Math.max(d,q[1])}return[a,b,c,d]};
  for(const r of D.r)put('r',...ext(r.p),r);for(const b of blds)put('b',...ext(b.p),b);for(const a of D.a)put('a',...ext(a.p),a);
  const paint=(g,t,s,R,Bs,As,small)=>{const path=p=>{g.beginPath();for(const a of p)g.lineTo(...t(a))};for(const a of As){path(a.p);g.fillStyle=a.k=='pitch'?'#6b7a4a':'#58663b';g.fill()}g.lineCap=g.lineJoin='round';
    for(const pass of[0,1])for(const r of R){if(small&&!r.big)continue;path(r.p);const w=r.big?Math.max(r.w,small?(r.m||r.fast?15:7):0):r.w;g.lineWidth=(w+(pass?0:small?6:3))*s;g.strokeStyle=pass?(r.m||r.fast?'#e2c27a':r.big?'#c8c4b4':'#8d8a7c'):'#24261f';g.stroke()}
    for(const b of Bs){path(b.p);g.closePath();g.fillStyle=b.H>9?'#a59d8b':'#8b8372';g.fill();if(!small){g.strokeStyle='#23251f';g.lineWidth=1.2;g.stroke()}}};
  // whole city
  const M=2048,big=document.createElement('canvas'),k=M/(2*HALF);big.width=big.height=M;{const g=big.getContext('2d'),t=q=>[(q[0]-CX+HALF)*k,(q[1]-CZ+HALF)*k];g.fillStyle='#2c2f26';g.fillRect(0,0,M,M);paint(g,t,k,[],[],D.a,true);
    for(let i=0;i<N*N;i++)if(grid[i]){g.fillStyle=col(grid[i],.5);g.fillRect((i%N)*S*k-.3,(i/N|0)*S*k-.3,S*k+.6,S*k+.6)}
    paint(g,t,k,D.r,blds,[],true);g.strokeStyle='#fff6d8';g.globalAlpha=.75;g.lineWidth=3.2;g.lineCap='round';for(const l of D.lines){g.beginPath();g.moveTo(...t([l[0],l[1]]));g.lineTo(...t([l[2],l[3]]));g.stroke()}g.globalAlpha=1}
  // around the player: 520 m wide, 2 pixels a metre, drawn again after every 90 m
  const L=520,P=1040,mini=document.createElement('canvas');mini.width=mini.height=P;const mg=mini.getContext('2d');let at0=null;
  const around=(x,z)=>{if(at0&&Math.abs(x-at0.x)<90&&Math.abs(z-at0.z)<90)return at0;x=Math.round(x);z=Math.round(z);const s=P/L,X=x-L/2,Z=z-L/2,t=q=>[(q[0]-X)*s,(q[1]-Z)*s],R=new Set(),B=new Set(),A=new Set();for(let i=Math.floor(X/Q);i<=Math.floor((X+L)/Q);i++)for(let j=Math.floor(Z/Q);j<=Math.floor((Z+L)/Q);j++){const c=cell.get(i*1000+j);if(c){c.r.forEach(e=>R.add(e));c.b.forEach(e=>B.add(e));c.a.forEach(e=>A.add(e))}}
    mg.fillStyle='#3a3e31';mg.fillRect(0,0,P,P);for(let j=Math.floor((Z-CZ+HALF)/S);j<=(Z+L-CZ+HALF)/S;j++)for(let i=Math.floor((X-CX+HALF)/S);i<=(X+L-CX+HALF)/S;i++){const h=i<0||j<0||i>=N||j>=N?0:grid[j*N+i];if(h){mg.fillStyle=col(h,.32);mg.fillRect(...t([CX-HALF+i*S,CZ-HALF+j*S]),S*s+1,S*s+1)}}
    paint(mg,t,s,R,B,A,false);mg.strokeStyle='#fff6d8aa';mg.lineWidth=5;for(const l of D.lines)if(Math.abs(l[0]-x)<L&&Math.abs(l[1]-z)<L){mg.beginPath();mg.moveTo(...t([l[0],l[1]]));mg.lineTo(...t([l[2],l[3]]));mg.stroke()}
    return at0={x,z,canvas:mini,size:L}};
  return{hood,hoodAt:at,names,big,around,CX,CZ,HALF,marks}}
