import { gunzipSync } from "node:zlib";
import { readFile, mkdir, writeFile, copyFile } from 'node:fs/promises';
import { COMMUNITY_PACK } from '../www/community-map.js';
const {id,name,attribution,land,roads,labels,points}=COMMUNITY_PACK;
// Open GTA 6 Map, CC BY 4.0. See README for projection and source revision.
const detail = JSON.parse(gunzipSync(await readFile(new URL('./detail.json.gz', import.meta.url))));
for(const batch of detail){
  if(!Number.isFinite(batch.width) || !Number.isFinite(batch.minZoom) || !Number.isInteger(batch.rgb) ||
     !batch.lines.length || batch.lines.some(row=>row.length<4 || row.length%2 || !row.every(Number.isFinite)))
    throw new Error('Invalid detail batch: '+batch.name);
}
const count = names => detail.filter(b=>names.includes(b.name)).reduce((n,b)=>n+b.lines.length,0);
if(count(['building'])<2634 || count(['street','main','minor','highway'])!==6337) throw new Error('Missing offline detail');
const map={detail,id,name,attribution,land,roads,labels,points:points.map(({id,name,type,kind,x,y,area,confidence,desc})=>({id,name,type,kind,x,y,area:area||'',confidence:confidence||'',desc:desc||''}))};
if(map.points.length<10000 || !map.land.length || !map.roads.length) throw new Error('Bundled community map incomplete');
if(new Set(map.points.map(p=>p.id)).size!==map.points.length) throw new Error('Duplicate point identifiers');
if(map.points.some(p=>['id','name','type','kind','area','confidence','desc'].some(k=>typeof p[k]!=='string') || !Number.isFinite(p.x) || !Number.isFinite(p.y))) throw new Error('Malformed native point');
if([map.land,map.roads].some(shapes=>shapes.some(shape=>!Array.isArray(shape)||shape.some(v=>!Array.isArray(v)||v.length<2||!Number.isFinite(v[0])||!Number.isFinite(v[1]))))) throw new Error('Malformed map geometry');
for(const dir of ['native-preview/ios/ViceNav/Resources','native-preview/android/app/src/main/assets']){
  await mkdir(dir,{recursive:true});
  await writeFile(dir+'/map.json',JSON.stringify(map));
}
console.log('Exported',map.points.length,'locations',map.roads.length,'road polylines');

const drawable='native-preview/android/app/src/main/res/drawable';
await mkdir(drawable,{recursive:true});
await copyFile('www/icon-512.png',drawable+'/ic_vicenav.png');
