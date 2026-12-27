// Serves the browser game with a few hooks, so that its city, models and drawn pictures can be written into the Godot project (see bake.js).
// The game's own files are not changed: the hooks are added while serving.  npx vite --config tools/godot_bake/vite.config.js
import fs from 'node:fs';import path from 'node:path';import{fileURLToPath}from'node:url';
const here=path.dirname(fileURLToPath(import.meta.url)),root=path.resolve(here,'../..'),out=path.resolve(root,'godot/bake');
const must=(s,a,b)=>{if(!s.includes(a))throw new Error('hook not found: '+a);return s.replace(a,()=>b)};
export default{root,base:'./',cacheDir:path.resolve(root,'node_modules/.vite-bake'),server:{port:5197,strictPort:true,watch:null},plugins:[{name:'bake',
  transform(s,id){const f=id.replace(/\\/g,'/').split('?')[0];
    if(f.endsWith('/src/world.js')){s=must(s,'yield;const e=c.e=emit(BS,scat);yield*e.run()}','if(window.__raw){c.raw={BS,scat};return}yield;const e=c.e=emit(BS,scat);yield*e.run()}');
      s=must(s,'const W={grass,','const W={block,fixed,fixedScat,loose,parts,LOW,mat,items,nums,names,nameP,TB,m1,MW,MH,tp,keep,inB,cell:cellOf,TILT,grass,');return s}
    if(f.endsWith('/src/main.js')){s=must(s,'let last=performance.now()','Object.assign(G,{MAKE,plane,chute,ZP,TS});let last=performance.now()');return s}
    if(f.endsWith('/src/chars.js'))return s+'\nexport const _T=T,_CLIP=CLIP,_FP=()=>FP;';
    if(f.endsWith('/src/kit.js')){s=must(s,'this.c=[]}','this.c=[];this.B=[]}');return must(s,'box(x,y,z,hx,hy,hz,yaw,col,s=.6){','box(x,y,z,hx,hy,hz,yaw,col,s=.6){if(window.__raw){this.B.push([x,y,z,hx,hy,hz,yaw,col,s]);return}')}
    return null},
  configureServer(v){v.middlewares.use('/bake',(q,r)=>{if(q.method!='POST'){r.statusCode=405;return r.end()}const p=path.resolve(out,'.'+decodeURIComponent(q.url.split('?')[0]));if(!p.startsWith(out)){r.statusCode=403;return r.end()}const b=[];q.on('data',d=>b.push(d));q.on('end',()=>{fs.mkdirSync(path.dirname(p),{recursive:true});fs.writeFileSync(p,Buffer.concat(b));r.end('ok')})})}}]};
