import {zones,land,roads,START,clamp} from './data.js';
const rng=(()=>{let s=423;return()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296}})();
const buildings=[];for(const z of zones){if(z.name==='EAST BANK')continue;
 const xs=z.name==='BAY ISLE'?[700,780,845]:[150,235,320,405,490,550];
 const ys=z.name==='BAY ISLE'?[260,345,440,525,610,680]:[140,220,300,370,440,520,600,680,760,840];
 for(let i=1;i<xs.length;i++)for(let j=1;j<ys.length;j++){
 const x=xs[i-1],y=ys[j-1],dx=xs[i]-x,dy=ys[j]-y;
 if(y<z.y-40||y>z.y+z.h-35)continue;
 for(let bx=0;bx<2;bx++)for(let by=0;by<2;by++)if(rng()>.15){
 const bw=dx*.29+rng()*4,bh=dy*.29+rng()*4;const h=(z.name==='PALM DISTRICT'&&i>1)?14+rng()*48:6+rng()*24;
 buildings.push({x:x+10+bx*dx*.42,y:y+11+by*dy*.42,w:bw,d:bh,h,color:Math.floor(rng()*4)});
 }
 }
}
const parks=[];for(let i=0;i<120;i++){let x=940+rng()*155,y=90+rng()*780;parks.push({x,y,r:3+rng()*8})}
for(let i=0;i<110;i++){let x=100+rng()*470,y=80+rng()*800;if(x<145||x>530||y<135||y>845)parks.push({x,y,r:2+rng()*5})}
const labels=[{x:365,y:105,t:'NORTH SHORE'},{x:351,y:460,t:'PALM DISTRICT'},{x:360,y:895,t:'SOUTH POINT'},{x:769,y:197,t:'BAY ISLE'},{x:1035,y:95,t:'EAST BANK'},{x:625,y:570,t:'SHELL BAY',water:true}];
export class WorldMap{
 constructor(canvas,onDraw,onTap){this.canvas=canvas;this.ctx=canvas.getContext('2d');this.onDraw=onDraw;this.onTap=onTap;this.center={x:530,y:475};this.yaw=-.16;this.pitch=50;this.zoom=1.1;this.route=null;this.pack=null;this.image=null;this.drag=new Map();this.raf=0;this.bind();new ResizeObserver(()=>this.invalidate()).observe(canvas);this.invalidate()}
 size(){let r=this.canvas.getBoundingClientRect();this.w=r.width;this.h=r.height;const dpr=Math.min(2,window.devicePixelRatio||1);const w=Math.round(this.w*dpr),h=Math.round(this.h*dpr);if(this.canvas.width!==w||this.canvas.height!==h){this.canvas.width=w;this.canvas.height=h}this.ctx.setTransform(dpr,0,0,dpr,0,0);this.s=Math.min(this.w/920,this.h/780)*this.zoom;this.cx=this.w*.5;this.cy=this.h*(this.w<761?.40:.5);this.cos=Math.cos(this.yaw);this.sin=Math.sin(this.yaw);this.cp=Math.cos(this.pitch*Math.PI/180);this.sp=Math.sin(this.pitch*Math.PI/180)}
 project(x,y,z=0){const dx=x-this.center.x,dy=y-this.center.y;return {x:this.cx+(dx*this.cos-dy*this.sin)*this.s,y:this.cy+((dx*this.sin+dy*this.cos)*this.cp-z*this.sp)*this.s}}
 unproject(x,y){const dx=(x-this.cx)/this.s,dy=(y-this.cy)/this.s/this.cp;return{x:this.center.x+dx*this.cos+dy*this.sin,y:this.center.y-dx*this.sin+dy*this.cos}}
 shape(points,fill,stroke,width=1){const c=this.ctx;c.beginPath();points.forEach((p,i)=>{const q=this.project(p[0],p[1],p[2]||0);i?c.lineTo(q.x,q.y):c.moveTo(q.x,q.y)});c.closePath();if(fill){c.fillStyle=fill;c.fill()}if(stroke){c.strokeStyle=stroke;c.lineWidth=width;c.stroke()}}
 line(points,color,width){const c=this.ctx;c.beginPath();points.forEach((p,i)=>{const q=this.project(p.x,p.y,p.z||0);i?c.lineTo(q.x,q.y):c.moveTo(q.x,q.y)});c.strokeStyle=color;c.lineWidth=width;c.lineCap='round';c.lineJoin='round';c.stroke()}
 draw(){this.size();if(!this.w||!this.h)return;const c=this.ctx;c.fillStyle=this.pack?'#181b35':'#153b46';c.fillRect(0,0,this.w,this.h);
 for(let x=-600;x<1800;x+=100)this.line([{x,y:-600},{x,y:1800}],this.pack?'#734a7950':'#2c58624a',.65);
 for(let y=-600;y<1800;y+=100)this.line([{x:-600,y},{x:1800,y}],this.pack?'#734a7950':'#2c58624a',.65);
 if(this.pack){this.drawPack();this.onDraw?.(this);return}
 for(const p of land){this.shape(p.map(([x,y])=>[x,y,-5]),'#2b514c','#6fa795',3);this.shape(p,'#416a5b','#759c84',2.2)}
 for(const z of zones){const {x,y,w,d,h}=z;this.shape([[x,y],[x+w,y],[x+w,y+h],[x,y+h]],z.tone,null)}
 for(const p of parks){const q=this.project(p.x,p.y);c.fillStyle='#294e48';c.beginPath();c.ellipse(q.x,q.y,Math.max(1,p.r*this.s),Math.max(1,p.r*this.s*this.cp),0,0,Math.PI*2);c.fill()}
 for(const r of roads){const w=(r.kind==='bridge'?16:r.kind==='avenue'?12:8)*this.s;this.line([r.a,r.b],r.kind==='bridge'?'#94aaa0':'#28464a',w+3*this.s);this.line([r.a,r.b],r.kind==='bridge'?'#818e80':'#77928a',w);if(r.kind!=='street')this.line([r.a,r.b],'#b1b6a9',Math.max(.65,this.s))}
 const colors=[['#9ab2a2','#637f76','#49685f'],['#b5b6a1','#7c9586','#596f66'],['#90a9a3','#5b7e7c','#50716b'],['#c0b79f','#8a8e7e','#637d73']];
 const sorted=buildings.slice().sort((a,b)=>this.project(a.x+a.w/2,a.y+a.d/2).y-this.project(b.x+b.w/2,b.y+b.d/2).y);
 for(const b of sorted){const {x,y,w,d,h}=b;const pts=[[x,y],[x+w,y],[x+w,y+d],[x,y+d]];const p=this.project(x,y,h);if(p.x<-100||p.x>this.w+100||p.y<-100||p.y>this.h+100)continue;const cs=colors[b.color];if(this.pitch>1){const faces=pts.map((a,i)=>{const n=pts[(i+1)%4];return {a,n,depth:(this.project(...a).y+this.project(...n).y)/2,i}}).sort((a,b)=>a.depth-b.depth);for(const f of faces)this.shape([[...f.a,0],[...f.n,0],[...f.n,h],[...f.a,h]],cs[1+f.i%2],'#385b5880',.55)}
 this.shape(pts.map(a=>[...a,h]),cs[0],'#ccd8c855',.65);}
 if(this.route){this.line(this.route.path,'#152d2d',8*this.s+3);this.line(this.route.path,'#dffa84',5*this.s+1.5)}
 for(const l of labels){const q=this.project(l.x,l.y);c.save();c.textAlign='center';c.font=(l.water?'italic ':'')+'800 '+(l.water?12:10)+'px system-ui';c.fillStyle=l.water?'#91bebd':'#dcf0dc';c.strokeStyle=l.water?'#1a3c49':'#365b51';c.lineWidth=3;c.strokeText(l.t,q.x,q.y);c.fillText(l.t,q.x,q.y);c.restore()}
 const start=this.project(START.x,START.y);c.fillStyle='#dffa8433';c.beginPath();c.arc(start.x,start.y,13,0,Math.PI*2);c.fill();c.fillStyle='#dffa84';c.beginPath();c.arc(start.x,start.y,6,0,Math.PI*2);c.fill();c.strokeStyle='#10252a';c.lineWidth=2;c.stroke();
 this.onDraw?.(this);}
 setPack(pack){this.pack=pack;this.image=null;if(pack?.image){const img=new Image();img.onload=()=>{if(this.pack===pack){this.image=img;this.invalidate()}};img.src=pack.image}this.reset()}
 drawPack(){const c=this.ctx,p=this.pack;if(this.image){const a=this.project(0,0),b=this.project(1200,0),d=this.project(0,1000);c.save();c.transform((b.x-a.x)/1200,(b.y-a.y)/1200,(d.x-a.x)/1000,(d.y-a.y)/1000,a.x,a.y);c.drawImage(this.image,0,0,1200,1000);c.restore()}
 for(const polygon of p.land)this.shape(polygon,'#3d3857','#a569a2',1.2);
 for(const r of p.roads)this.line(r.map(([x,y])=>({x,y})),'#9d799f',Math.max(.65,1.1*this.s));
 const sorted=p.buildings.slice().sort((a,b)=>this.project(a.x,a.y).y-this.project(b.x,b.y).y);
 for(const b of sorted){const pts=[[b.x,b.y],[b.x+b.w,b.y],[b.x+b.w,b.y+b.d],[b.x,b.y+b.d]];if(this.pitch>1)for(let i=0;i<4;i++){const a=pts[i],d=pts[(i+1)%4];this.shape([[...a,0],[...d,0],[...d,b.h],[...a,b.h]],'#5b4265','#392f4e',.8)}this.shape(pts.map(a=>[...a,b.h]),'#d5a9c5','#795a85',.8)}
 for(const l of p.labels){const q=this.project(l.x,l.y);c.font='700 12px system-ui';c.textAlign='center';c.strokeStyle='#201b32';c.lineWidth=3;c.strokeText(l.name,q.x,q.y);c.fillStyle='#fff1f7';c.fillText(l.name,q.x,q.y)}
 }
 invalidate(){if(!this.raf)this.raf=requestAnimationFrame(()=>{this.raf=0;this.draw()})}
 pan(dx,dy){if(!this.s)return;const d=this.unproject(this.cx-dx,this.cy-dy);this.center.x=clamp(d.x,-200,1400);this.center.y=clamp(d.y,-200,1200);this.invalidate()}
 zoomBy(r){this.zoom=clamp(this.zoom*r,.48,this.pack?.id==='community-leonida'?24:3.7);this.invalidate()}
 setPitch(v){this.pitch=clamp(v,0,65);this.invalidate()}
 centerOn(p){this.center={x:p.x,y:p.y};this.invalidate()}
 reset(){this.center=this.pack?{x:600,y:500}:{x:530,y:475};this.zoom=this.pack?.id==='personal'||this.pack?.id==='community-leonida'?0.85:1.1;this.yaw=this.pack?0:-.16;this.pitch=this.pack?0:50;this.invalidate()}
 bind(){let last=null,moved=false,initial=null;const local=e=>({x:e.offsetX,y:e.offsetY});this.canvas.addEventListener('pointerdown',e=>{this.canvas.setPointerCapture(e.pointerId);this.drag.set(e.pointerId,local(e));if(this.drag.size===1){last=local(e);initial=last;moved=false}else moved=true});
 this.canvas.addEventListener('pointermove',e=>{if(!this.drag.has(e.pointerId))return;const before=[...this.drag.values()];this.drag.set(e.pointerId,local(e));const after=[...this.drag.values()];if(after.length===1){const p=after[0];if(!last)last=p;if(Math.hypot(p.x-initial.x,p.y-initial.y)>5)moved=true;if(moved)this.pan(p.x-last.x,p.y-last.y);last=p}else if(after.length===2){const metric=arr=>({len:Math.hypot(arr[0].x-arr[1].x,arr[0].y-arr[1].y),a:Math.atan2(arr[1].y-arr[0].y,arr[1].x-arr[0].x),x:(arr[0].x+arr[1].x)/2,y:(arr[0].y+arr[1].y)/2});const a=metric(before),b=metric(after);if(a.len>3)this.zoomBy(b.len/a.len);this.yaw+=b.a-a.a;this.pan(b.x-a.x,b.y-a.y);this.invalidate();moved=true}});
 const end=(e,cancel)=>{if(!this.drag.has(e.pointerId))return;this.drag.delete(e.pointerId);if(!this.drag.size&&!moved&&!cancel){const p=local(e);this.onTap?.(this.unproject(p.x,p.y))}last=[...this.drag.values()][0]||null;if(!this.drag.size)initial=null};this.canvas.addEventListener('pointerup',e=>end(e,false));this.canvas.addEventListener('pointercancel',e=>end(e,true));
 this.canvas.addEventListener('wheel',e=>{e.preventDefault();this.zoomBy(Math.exp(-e.deltaY*.0015))},{passive:false});this.canvas.addEventListener('keydown',e=>{const actions={ArrowLeft:()=>this.pan(45,0),ArrowRight:()=>this.pan(-45,0),ArrowUp:()=>this.pan(0,45),ArrowDown:()=>this.pan(0,-45),'+':()=>this.zoomBy(1.15),'=':()=>this.zoomBy(1.15),'-':()=>this.zoomBy(.87)};if(actions[e.key]){e.preventDefault();actions[e.key]()}})
 }
}
