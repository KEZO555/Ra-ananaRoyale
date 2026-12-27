// The street network as a graph: where bots walk, and the nearest street point to any place.
import {lerp} from './util.js';
export function roadNet(D,inB,H,lim){
  const nodes=[],key=new Map(),nid=(x,z)=>{const k=Math.round(x*2)*20000+Math.round(z*2);let i=key.get(k);if(i==null){i=nodes.length;nodes.push({x,z,y:H(x,z),e:[]});key.set(k,i)}return i};
  for(const r of D.r){if(r.fast)continue;for(let i=1;i<r.p.length;i++){const a=r.p[i-1],b=r.p[i],l=Math.hypot(b[0]-a[0],b[1]-a[1]),n=Math.max(1,Math.ceil(l/22));let q=nid(...a);for(let k=1;k<=n;k++){const w=nid(lerp(a[0],b[0],k/n),lerp(a[1],b[1],k/n));if(w!=q){nodes[q].e.push(w);nodes[w].e.push(q)}q=w}}}
  const comp=new Int32Array(nodes.length).fill(-1);let best=0,bn=0;for(let i=0,c=0;i<nodes.length;i++)if(comp[i]<0){const st=[i];let n=0;comp[i]=c;while(st.length){const v=st.pop();n++;for(const w of nodes[v].e)if(comp[w]<0){comp[w]=c;st.push(w)}}if(n>bn){bn=n;best=c}c++}
  const main=nodes.map((_,i)=>i).filter(i=>comp[i]==best&&!inB(nodes[i].x,nodes[i].z)&&nodes[i].x>lim.x0+8&&nodes[i].x<lim.x1-8&&nodes[i].z>lim.z0+8&&nodes[i].z<lim.z1-8);
  const S=60,B=new Map(),bk=(i,j)=>i*1000+j;for(const i of main){const k=bk(Math.floor(nodes[i].x/S),Math.floor(nodes[i].z/S));(B.get(k)||B.set(k,[]).get(k)).push(i)}
  const nearest=(x,z)=>{const a=Math.floor(x/S),b=Math.floor(z/S);let o=main[0],m=1e12;for(let r=0;r<60;r++){for(let i=-r;i<=r;i++)for(let j=-r;j<=r;j+=Math.abs(i)==r?1:2*r||1)for(const n of B.get(bk(a+i,b+j))||[]){const d=(nodes[n].x-x)**2+(nodes[n].z-z)**2;if(d<m){m=d;o=n}}if(m<(r*S)**2)break}return o};
  // A* with a binary heap
  const path=(a,b,max=6000)=>{const g=new Map([[a,0]]),from=new Map(),h=[[0,a]],T=nodes[b],done=new Set();let it=0,found=false;
    const push=e=>{let i=h.push(e)-1;while(i){const p=(i-1)>>1;if(h[p][0]<=h[i][0])break;[h[p],h[i]]=[h[i],h[p]];i=p}},pop=()=>{const t=h[0],e=h.pop();if(h.length){h[0]=e;let i=0;for(;;){let l=2*i+1;if(l>=h.length)break;if(l+1<h.length&&h[l+1][0]<h[l][0])l++;if(h[i][0]<=h[l][0])break;[h[l],h[i]]=[h[i],h[l]];i=l}}return t};
    while(h.length&&it++<max){const v=pop()[1];if(v==b){found=true;break}if(done.has(v))continue;done.add(v);const n=nodes[v],gv=g.get(v);for(const w of n.e){const q=nodes[w],d=gv+Math.hypot(q.x-n.x,q.z-n.z);if(d<(g.get(w)??1e12)){g.set(w,d);from.set(w,v);push([d+Math.hypot(T.x-q.x,T.z-q.z),w])}}}
    if(!found)return[];const o=[];let c=b;while(c!=null){o.push(nodes[c]);if(c==a)break;c=from.get(c)}return o.reverse()};
  const within=(x,z,r)=>{const o=[],a=Math.floor(x/S),b=Math.floor(z/S),n=Math.ceil(r/S);for(let i=-n;i<=n;i++)for(let j=-n;j<=n;j++)for(const k of B.get(bk(a+i,b+j))||[])if((nodes[k].x-x)**2+(nodes[k].z-z)**2<r*r)o.push(k);return o};
  return{nodes,main,nearest,path,within}}
