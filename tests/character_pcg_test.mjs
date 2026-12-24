import assert from 'node:assert/strict';
import { existsSync,readFileSync } from 'node:fs';
import { render,sheets } from '../art_pipeline/knight_pixels.mjs';
import { compile } from '../art_pipeline/build_knight.mjs';
import { sampleKeys,bones } from '../art_pipeline/pcg/rig.mjs';
import { validate } from '../art_pipeline/pcg/server.mjs';

const keys={0:{arm:0},10:{arm:30}};
assert.equal(sampleKeys({keys},5,24).arm,15);
assert.equal(sampleKeys({keys},2.5,24).arm,4.6875);
assert.equal(sampleKeys({keys,mode:'hold'},9.5,24).arm,0);
assert.notDeepEqual(render('run',5.5).pixels,render('run',5).pixels);
assert.notDeepEqual(render('attack',14.5).pixels,render('attack',15).pixels);
assert.equal(sampleKeys({keys,mode:'hold'},6,24).arm,0);
assert.equal(sampleKeys({keys,mode:'single'},6,24).arm,undefined);
const project={version:1,scales:{'03':1.4},clips:{run:{keys}},layers:[]};
const base=render('run',5);
const posed=render('run',5,project);
assert.deepEqual(posed.rig.knee,base.rig.knee);
assert.notDeepEqual(posed.rig.wrist,base.rig.wrist);
for(const bone of Object.keys(bones)) {
    const length=([a,b])=>Math.hypot(a[0]-b[0],a[1]-b[1]);
    assert(Math.abs(length(posed.rig[bone])-length(base.rig[bone]))<1e-6,bone);
}
assert.deepEqual(posed.rig.elbow[1],posed.rig.wrist[0]);
const pixel={name:'pixel',clip:'idle',frame:0,slot:'root',w:1,h:1,scale:1,rotation:0,
    x:25,y:-4,rgba:Buffer.from([34,76,124,255]).toString('base64')};
project.layers.push(pixel);
validate(project);
const i=(100*144+115);
const rgba=()=>Array.from(render('idle',0,project).pixels.slice(4*i,4*i+4));
assert.deepEqual(rgba(),[34,76,124,255]);
project.clips.idle={paint:{0:{[i]:-1}}};
assert.deepEqual(rgba(),[0,0,0,0]);
assert.deepEqual(render('idle',1,project).pixels,render('idle',1).pixels);
pixel.x=75;
assert(render('idle',0,project).overflow);
assert.throws(()=>compile(project),/idle · F0/);
assert.throws(()=>validate({...project,scales:{'03':-1}}));
const path='art_pipeline/pcg/applied.json';
const applied=existsSync(path)?JSON.parse(readFileSync(path,'utf8')):{};
for(const [name,bytes] of Object.entries(compile(applied)))
    assert(bytes.equals(readFileSync('assets/descent/player/'+name)),name+' differs from applied rig');
console.log('PASS  rig, keys, art, erase, crop guard, game sheets and glove track ·',
    sheets.reduce((n,s)=>n+s.rows.length*s.count,0),'frames');
