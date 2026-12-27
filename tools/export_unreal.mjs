// Saves what tools/export_unreal_page.js sends from the open game. 1) npm run dev  2) node tools/export_unreal.mjs  3) in the game's browser console: (await import('/tools/export_unreal_page.js')).default()
import http from 'http'; import fs from 'fs';
fs.mkdirSync('unreal',{recursive:true});const ok=['raanana-city.glb','raanana-objects.json'];let left=ok.length;
const s=http.createServer((q,r)=>{r.setHeader('Access-Control-Allow-Origin','http://localhost:5199');r.setHeader('Access-Control-Allow-Methods','PUT');const f=q.url.slice(1);if(q.method=='OPTIONS')return r.end();if(q.method!='PUT'||!ok.includes(f)||q.headers.origin!='http://localhost:5199'){r.statusCode=403;return r.end()}
  const w=fs.createWriteStream('unreal/'+f);q.pipe(w);w.on('finish',()=>{console.log(f,(fs.statSync('unreal/'+f).size/1e6).toFixed(1)+' MB');r.end('ok');if(!--left){s.closeAllConnections?.();s.close()}})}).listen(5211,'127.0.0.1',()=>console.log('waiting for the game'));
setTimeout(()=>process.exit(1),240000).unref();
