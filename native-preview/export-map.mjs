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
const base='leonida-source/public/';
const readData=async key=>JSON.parse(await readFile(base+'data/'+key+'.json','utf8'));
const [locations,places,categories,surface,districts]=await Promise.all(['locations','places','categories','surface','districts'].map(readData));
// Source grid: 256 / 2^z units per tile. Shared by markers, buildings and routes.
const project = (x,y) => [x*1.65-66.27,y*1.65-318.565];
const kinds = new Map(categories.kinds.map(c=>[c.key,c]));
const records = new Map([...locations,...places].map(p=>[p.id,p]));
const pins = points.map(p=>{
  const src=records.get(p.id);
  if(!src) throw Error("Unknown marker "+p.id);
  const [x,y]=project(src.x,src.y), cat=kinds.get(src.kind);
  if(!cat || !Number.isFinite(x+y)) throw Error("Bad marker "+p.id);
  const shot=src.screenshot;
  const district=districts.find(d=>d.rings.reduce((odd,r)=>odd!==contains(r,src.x,src.y),false))?.name || src.area?.split(',').pop()?.trim() || 'Other';
  const tags=['District · '+district,'Category · '+cat.name];
  if(src.type)tags.push((src.kind==='shop'?'Shop · ':'Type · ')+src.type);
  if(shot) tags.push('Screenshots');
  return {...p,tags,x,y,kind:src.kind,name:src.name||p.name,desc:src.description||p.desc||'',
    area:src.area||p.area||'',confidence:src.confidence||p.confidence||'',
    rgb:parseInt(cat.colour.slice(1),16),icon:cat.icon,
    shot:shot && /^screenshots\/[\w.-]+$/.test(shot)?'https://gta6.fbritoferreira.com/'+shot:''};
});
if(records.size!==pins.length) throw Error("Source and local IDs differ");
function contains(r,x,y){
  let hit=false;
  for(let i=0,j=r.length-1;i<r.length;j=i++){
    const [a,b]=r[i],[c,d]=r[j];
    if((b>y)!==(d>y) && x<(c-a)*(y-b)/(d-b)+a)hit=!hit;
  }
  return hit;
}
const buildings=[];
for(const f of surface.features.filter(f=>f.properties.layer==='building')){
  const g=f.geometry;
  for(const poly of g.type==='Polygon'?[g.coordinates]:g.coordinates){
    const ring=poly[0].map(([x,y])=>project(x,y));
    const xs=ring.map(p=>p[0]),ys=ring.map(p=>p[1]);
    const left=Math.min(...xs),right=Math.max(...xs),top=Math.min(...ys),bottom=Math.max(...ys);
    const ids=[];
    for(let i=0;i<pins.length;i++){
      const {x,y}=pins[i];
      if(x>=left&&x<=right&&y>=top&&y<=bottom&&contains(ring,x,y)&&!poly.slice(1).some(h=>contains(h,(x+66.27)/1.65,(y+318.565)/1.65)))ids.push(i);
    }
    const rise=Math.min(4,0.45+Math.sqrt((right-left)*(bottom-top))*0.65);
    const rings=poly.map((coords,n)=>{
      const r=coords.map(([a,b])=>project(a,b));
      const area=r.slice(1).reduce((sum,[x,y],i)=>sum+r[i][0]*y-r[i][1]*x,0);
      if((area<0)!==(n>0))r.reverse();
      return r.flat();
    });
    for(const i of ids)pins[i].tags.push('Inside buildings');
    buildings.push({rings,cx:(left+right)/2,cy:(top+bottom)/2,radius:Math.hypot(right-left,bottom-top)/2,rise,ids, key:'b-'+buildings.length});
  }
}
for(const b of buildings){
  if(!Number.isFinite(b.radius+b.cx+b.cy+b.rise)) throw Error('Invalid bounds');
  for(const [i,r] of b.rings.entries()){
    if(r.length<8 || r[0]!==r.at(-2) || r[1]!==r.at(-1))throw Error('Open ring '+b.key);
    let area=0;
    for(let j=2;j<r.length;j+=2)area+=r[j-2]*r[j+1]-r[j-1]*r[j];
    if((i===0 && area<=0)||(i>0 && area>=0)) throw Error('Winding '+b.key);
  }
}
if(!pins.some(p=>p.tags.includes("Screenshots")&&p.tags.includes("Inside buildings")&&p.tags.some(t=>t.startsWith("District · "))))throw Error("Missing filters");
if(buildings.length<2634 || !pins.some(p=>p.shot))throw Error('Missing buildings or photos');
console.log('Buildings',buildings.length,'with pins',buildings.filter(b=>b.ids.length).length,'screenshots',pins.filter(p=>p.shot).length);

import { readdir } from 'node:fs/promises';
const tiles=[];
for(const z of [0,2]){
  for(const file of await readdir(base+'tiles/day/'+z)){
    if(!/^\d+,\d+,\d+\.webp$/.test(file))continue;
    const [,row,col]=file.split('.')[0].split(',').map(Number);
    const span=256/2**z,[x,y]=project(col*span,row*span);
    tiles.push({x,y,size:span*1.65,file,z});
  }
}
if(!tiles.some(t=>t.z===2)||!tiles.some(t=>t.z===0))throw Error('Missing Day map');
const map={detail:[],tiles,buildings,id,name,attribution,land,roads,labels,points:pins};
if(map.points.length<10000 || !map.land.length || !map.roads.length) throw new Error('Bundled community map incomplete');
if(new Set(map.points.map(p=>p.id)).size!==map.points.length) throw new Error('Duplicate point identifiers');
if(map.points.some(p=>['id','name','type','kind','area','confidence','desc'].some(k=>typeof p[k]!=='string') || !Number.isFinite(p.x) || !Number.isFinite(p.y))) throw new Error('Malformed native point');
if([map.land,map.roads].some(shapes=>shapes.some(shape=>!Array.isArray(shape)||shape.some(v=>!Array.isArray(v)||v.length<2||!Number.isFinite(v[0])||!Number.isFinite(v[1]))))) throw new Error('Malformed map geometry');
for(const dir of ['native-preview/ios/ViceNav/Resources','native-preview/android/app/src/main/assets']){
  await mkdir(dir,{recursive:true});
  for(const t of tiles)await copyFile(base+'tiles/day/'+t.z+'/'+t.file,dir+'/'+t.file);
  await writeFile(dir+'/map.json',JSON.stringify(map));
}
console.log('Exported',map.points.length,'locations',map.roads.length,'road polylines');

const drawable='native-preview/android/app/src/main/res/drawable';
await mkdir(drawable,{recursive:true});
await copyFile('www/icon-512.png',drawable+'/ic_vicenav.png');
