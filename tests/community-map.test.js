import {test} from 'node:test';
import assert from 'node:assert/strict';
import {COMMUNITY_PACK,catalog,attribution} from '../www/community-map.js';
import {clusterPoints} from '../www/cluster.js';
import {packPoints,packProgress} from '../www/map-pack.js';
test('bundled map has all 11254 unique location records, 54 licensed categories and valid coordinates',()=>{const p=packPoints(COMMUNITY_PACK);assert.equal(p.length,11254);assert.equal(new Set(p.map(x=>x.id)).size,p.length);assert.equal(Object.keys(catalog).length,54);assert.ok(p.every(x=>x.x>=0&&x.x<=1200&&x.y>=0&&x.y<=1000&&catalog[x.kind]));assert.ok(COMMUNITY_PACK.land.length>0&&COMMUNITY_PACK.roads.length>=1400);assert.equal(attribution.license,'CC BY 4.0');assert.deepEqual(packProgress(p,new Set([p[0].id])),{total:11254,done:1})});
test('clusters cover visible points, preserve selected pin and cap markers by screen cells',()=>{const p=packPoints(COMMUNITY_PACK),project=(x,y)=>({x:x/4,y:y/4}),groups=clusterPoints(p,project,300,250,p[0].id);assert.equal(groups.reduce((n,g)=>n+g.points.length,0),p.length);assert.ok(groups.length<=31);assert.equal(groups.find(g=>g.key==='selected:'+p[0].id).points.length,1)});
