// User-supplied offline maps. No external assets or executable content are loaded.
export const MAX_PACK_BYTES=2_500_000;
export const PACK_TYPES=['mission','collectible','landmark','service','activity','stunt','vehicle','custom'];
export const EMPTY_PACK={id:'personal',name:'My map',attribution:'Your personal map workspace',land:[],roads:[],buildings:[],labels:[],points:[]};
const fail=m=>{throw new Error(m)};
const arr=(v,max,label)=>{if(v===undefined)return [];if(!Array.isArray(v)||v.length>max)fail('Invalid '+label);return v};
const str=(v,max,label,required=false)=>{if(v===undefined&&!required)return '';if(typeof v!=='string'||v.length>max||(required&&!v.trim()))fail('Invalid '+label);return v.trim()};
const id=v=>{if(typeof v!=='string'||!(/^[a-zA-Z0-9_-]{1,64}$/).test(v))fail('Invalid ID');return v};
const n=(v,min,max)=>{if(typeof v!=='number'||!Number.isFinite(v)||v<min||v>max)fail('Coordinates outside map bounds');return v};
const xy=p=>{if(!Array.isArray(p)||p.length!==2)fail('Invalid coordinate');return [n(p[0],0,1200),n(p[1],0,1000)]};
export function parsePack(text){
 if(typeof text!=='string'||new TextEncoder().encode(text).length>MAX_PACK_BYTES)fail('Map pack exceeds 2.5 MB');
 let p;try{p=JSON.parse(text)}catch{fail('Map pack must be valid JSON')}
 if(!p||p.version!==1||!['object'].includes(typeof p))fail('Unsupported map-pack version');
 const packId=id(p.id);if(['personal','demo','community-leonida'].includes(packId))fail('Reserved map-pack ID');
 const seen=new Set();
 const geometry=(v,min,max,label)=>arr(v,max,label).map(r=>{const pts=arr(r,500,label).map(xy);if(pts.length<min)fail('Invalid '+label);return pts});
 const points=arr(p.points,1500,'locations').map(q=>{
   if(!q||typeof q!=='object')fail('Invalid location');const key=id(q.id);if(seen.has(key))fail('Duplicate location ID');seen.add(key);
   if(!PACK_TYPES.includes(q.type))fail('Unknown location category');
   return {id:key,name:str(q.name,120,'location name',true),type:q.type,x:n(q.x,0,1200),y:n(q.y,0,1000),area:str(q.area,120,'area'),desc:str(q.desc,2000,'description'),steps:arr(q.steps,30,'objectives').map(s=>str(s,250,'objective',true)),spoiler:q.spoiler===true};
 });
 const buildings=arr(p.buildings,2000,'buildings').map(b=>{if(!b||typeof b!=='object')fail('Invalid building');const x=n(b.x,0,1200),y=n(b.y,0,1000);return {x,y,w:n(b.w,1,1200-x),d:n(b.d,1,1000-y),h:n(b.h,0,150)}});
 const labels=arr(p.labels,200,'labels').map(l=>{if(!l||typeof l!=='object')fail('Invalid label');return {x:n(l.x,0,1200),y:n(l.y,0,1000),name:str(l.name,100,'label',true)}});
 const image=p.image===undefined?'':str(p.image,2_300_000,'background image');
 if(image&&!/^data:image\/(png|jpeg|webp);base64,[A-Za-z0-9+/]+={0,2}$/.test(image))fail('Only embedded PNG, JPEG or WebP backgrounds are supported');
 return {version:1,id:packId,name:str(p.name,100,'map name',true),attribution:str(p.attribution,300,'attribution',true),land:geometry(p.land,3,300,'land'),roads:geometry(p.roads,2,1000,'roads'),buildings,labels,points,...(image?{image}:{})};
}
export function packPoints(pack){return pack.points.map(p=>({...p,id:'pack:'+pack.id+':'+p.id,packId:pack.id}))}
export function packProgress(items,completed){return {total:items.length,done:items.filter(p=>completed.has(p.id)).length}}
