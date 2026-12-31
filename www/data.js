export const CATEGORIES = {
  mission:{label:'Missions',icon:'flag',color:'#ff927d'},
  collectible:{label:'Collectibles',icon:'gem',color:'#bca6ff'},
  landmark:{label:'Landmarks',icon:'spark',color:'#64e3cb'},
  service:{label:'Services',icon:'store',color:'#f7cf74'},
  activity:{label:'Activities',icon:'spark',color:'#ff9cc9'},
  stunt:{label:'Stunts',icon:'route',color:'#ffb876'},
  vehicle:{label:'Vehicles',icon:'car',color:'#62e8f4'},
  custom:{label:'Waypoints',icon:'pin',color:'#dffa84'}
};
export const zones=[
 {name:'NORTH SHORE',x:100,y:100,w:460,h:235,tone:'#416963'},
 {name:'PALM DISTRICT',x:125,y:335,w:435,h:255,tone:'#47665c'},
 {name:'SOUTH POINT',x:185,y:590,w:375,h:300,tone:'#3a5c55'},
 {name:'BAY ISLE',x:665,y:225,w:205,h:445,tone:'#4e7165'},
 {name:'EAST BANK',x:930,y:80,w:150,h:800,tone:'#32584f'}
];
export const land=[
 [[82,92],[175,50],[340,72],[560,42],[596,150],[575,323],[595,481],[573,625],[605,760],[552,925],[300,957],[175,883],[127,690],[74,539],[96,338],[62,214]],
 [[656,205],[749,173],[859,214],[900,360],[883,508],[902,620],[841,717],[711,739],[649,650],[669,496],[637,362]],
 [[925,30],[1125,25],[1125,950],[970,965],[925,838],[916,638],[937,469],[920,280]]
];
export const roads=[];export const nodes={};export const edges={};
function roadNode(x,y){const id=x+','+y;nodes[id]={id,x,y};edges[id]??=[];return id}
function edge(x1,y1,x2,y2,kind='street'){const a=roadNode(x1,y1),b=roadNode(x2,y2);const d=Math.hypot(x2-x1,y2-y1);edges[a].push({to:b,d});edges[b].push({to:a,d});roads.push({a:nodes[a],b:nodes[b],kind})}
function grid(xs,ys){for(const y of ys)for(let i=1;i<xs.length;i++)edge(xs[i-1],y,xs[i],y,y===440?'avenue':'street');for(const x of xs)for(let i=1;i<ys.length;i++)edge(x,ys[i-1],x,ys[i],x===490?'avenue':'street')}
grid([150,235,320,405,490,550],[140,220,300,370,440,520,600,680,760,840]);
grid([700,780,845],[260,345,440,525,610,680]);
grid([960,1030,1090],[110,220,345,440,525,610,760,865]);
edge(550,440,700,440,'bridge');edge(845,440,960,440,'bridge');edge(550,680,700,680,'bridge');edge(845,260,960,220,'bridge');
export const points=[
 {id:'m1',name:'First Light',type:'mission',x:320,y:370,area:'Palm District',desc:'Sample story mission used to demonstrate waypoint routing and mission tracking.',steps:['Reach the marked meeting point','Review the demo objectives','Mark this mission complete'],difficulty:'Story'},
 {id:'m2',name:'The Long Way Home',type:'mission',x:845,y:525,area:'Bay Isle',desc:'A sample side mission across the bay.',steps:['Travel to Bay Isle','Find the meeting point','Complete the example objective'],difficulty:'Side quest'},
 {id:'m3',name:'After Hours',type:'mission',x:405,y:760,area:'South Point',desc:'Sample evening activity with a spoiler-gated objective.',steps:['Meet at the marked location','Investigate the demo location','Return to the waypoint'],difficulty:'Side quest',spoiler:true},
 {id:'m4',name:'Northbound',type:'mission',x:490,y:220,area:'North Shore',desc:'A sample mission in the northern district.',steps:['Reach the district','Check the objective','Return to the marked location'],difficulty:'Story'},
 {id:'c1',name:'Hidden postcard',type:'collectible',x:235,y:220,area:'North Shore',desc:'An example collectible for completion tracking.',steps:['Search the nearby demo area','Mark as collected']},
 {id:'c2',name:'Sunset token',type:'collectible',x:780,y:610,area:'Bay Isle',desc:'A sample collectible on the island.',steps:['Inspect the marked area','Mark as collected']},
 {id:'c3',name:'Street art find',type:'collectible',x:150,y:520,area:'Palm District',desc:'An example street-art discovery.',steps:['Visit the example location','Mark as collected']},
 {id:'c4',name:'Lost keepsake',type:'collectible',x:405,y:840,area:'South Point',desc:'An example hidden item.',steps:['Search the demo location','Mark as collected']},
 {id:'l1',name:'Harbor Lookout',type:'landmark',x:550,y:300,area:'North Shore',desc:'A scenic demo viewpoint overlooking the harbor.',steps:['Visit the lookout']},
 {id:'l2',name:'Ocean Boardwalk',type:'landmark',x:845,y:345,area:'Bay Isle',desc:'A sample waterfront landmark.',steps:['Visit the boardwalk']},
 {id:'l3',name:'South Marina',type:'landmark',x:320,y:840,area:'South Point',desc:'A sample marina and exploration point.',steps:['Visit the marina']},
 {id:'l4',name:'Wetland Trail',type:'landmark',x:1030,y:760,area:'East Bank',desc:'An example nature trail.',steps:['Visit the trail']},
 {id:'s1',name:'Palm Garage',type:'service',x:405,y:520,area:'Palm District',desc:'Sample vehicle service point.',steps:[]},
 {id:'s2',name:'Bay Market',type:'service',x:700,y:345,area:'Bay Isle',desc:'Sample shopping location.',steps:[]},
 {id:'s3',name:'North Rest Stop',type:'service',x:150,y:140,area:'North Shore',desc:'Sample neighborhood service point.',steps:[]},
 {id:'s4',name:'East Fuel Stop',type:'service',x:1030,y:220,area:'East Bank',desc:'Sample fuel and supplies marker.',steps:[]}
];
export const START={x:405,y:440,name:'Demo start'};
export const distance=(a,b)=>Math.hypot(a.x-b.x,a.y-b.y);
export function nearestNode(p){return Object.values(nodes).reduce((a,b)=>distance(p,a)<distance(p,b)?a:b)}
export function shortestPath(start,end){
 const src=nearestNode(start),dst=nearestNode(end),dist={[src.id]:0},prev={},unseen=new Set(Object.keys(nodes));
 while(unseen.size){let best=null;for(const id of unseen)if(best===null||(dist[id]??Infinity)<(dist[best]??Infinity))best=id;if(best===null||dist[best]===undefined)break;unseen.delete(best);if(best===dst.id)break;for(const e of edges[best]){const v=dist[best]+e.d;if(v<(dist[e.to]??Infinity)){dist[e.to]=v;prev[e.to]=best}}}
 if(dist[dst.id]===undefined)return null;let ids=[dst.id];while(ids[0]!==src.id)ids.unshift(prev[ids[0]]);
 const path=[start,...ids.map(id=>nodes[id]),end].filter((p,i,a)=>i===0||distance(p,a[i-1])>.1);
 return {path,distance:path.slice(1).reduce((s,p,i)=>s+distance(p,path[i]),0)};
}
export const clamp=(n,a,b)=>Math.max(a,Math.min(b,n));
export function routeInstructions(path){if(path.length<2)return ['You are at the destination'];return path.slice(1).map((p,i)=>{const prev=path[i],dx=p.x-prev.x,dy=p.y-prev.y;const dir=Math.abs(dx)>Math.abs(dy)?(dx>0?'east':'west'):(dy>0?'south':'north');return 'Head '+dir+' · '+Math.round(distance(prev,p))+' m'})}
export function getProgress(items,completed){const track=items.filter(p=>p.type==='mission'||p.type==='collectible'||p.type==='landmark');return {done:track.filter(p=>completed.has(p.id)).length,total:track.length}}
