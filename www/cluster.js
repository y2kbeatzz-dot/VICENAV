// Screen-space grouping keeps the DOM bounded even with thousands of offline markers.
export function clusterPoints(points,project,width,height,selected,cell=52){
 const groups=new Map();
 for(const p of points){
  const q=project(p.x,p.y,3);
  if(q.x<0||q.x>width||q.y<0||q.y>height)continue;
  const key=p.id===selected?'selected:'+p.id:Math.floor(q.x/cell)+':'+Math.floor(q.y/cell);
  let g=groups.get(key);if(!g){g={key,points:[],x:0,y:0,wx:0,wy:0};groups.set(key,g)}
  g.points.push(p);g.x+=q.x;g.y+=q.y;g.wx+=p.x;g.wy+=p.y;
 }
 return [...groups.values()].map(g=>({...g,x:g.x/g.points.length,y:g.y/g.points.length,wx:g.wx/g.points.length,wy:g.wy/g.points.length}));
}
