import {test} from 'node:test';
import assert from 'node:assert/strict';
import {mediaKind,formatTime,nextIndex} from '../www/media.js';
test('local media types and unsupported file rejection',()=>{assert.equal(mediaKind({name:'song.MP3',type:''}),'audio');assert.equal(mediaKind({name:'clip.mov',type:''}),'video');assert.equal(mediaKind({name:'picture.png',type:'image/png'}),null);assert.equal(mediaKind({name:'voice',type:'audio/wav'}),'audio')});
test('playback clocks and queue edges',()=>{assert.equal(formatTime(125.7),'2:05');assert.equal(formatTime(Infinity),'0:00');assert.equal(nextIndex(3,2),0);assert.equal(nextIndex(3,0,-1),2);assert.equal(nextIndex(0,0),-1);assert.equal(nextIndex(3,0,1,true,()=>.99),2)});
