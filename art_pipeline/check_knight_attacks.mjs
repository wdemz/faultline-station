import assert from 'node:assert/strict';
import {bladeProfile, attackPose, backSwordPose, defensePose, strikes, strikeKey, strikeFrames} from './knight_attacks.mjs';
import {runPose} from './knight_run.mjs';
import {actionPose,climbPose,traversePose} from './knight_motion.mjs';
import {ballroomClips,ballroomPose} from './knight_ballroom.mjs';
import {readFileSync} from 'node:fs';

const {cos,sin,hypot,min,max,abs}=Math;
const stances=['sheathe','charge','charge_ready','guard','guard_ready','block','parry'];
const point=(p,x,y)=>[p.hip[0]+x*cos(p.lean)-y*sin(p.lean), p.hip[1]+x*sin(p.lean)+y*cos(p.lean)];
const distance=(a,b)=>hypot(a[0]-b[0],a[1]-b[1]);

function check(p,label) {
    for (const [sign,hand,foot,angle] of [[-1,p.nearHand,p.front,p.fa],[1,p.farHand,p.rear,p.ra]]) {
        const ankle=[foot[0],foot[1]-max(4,3*cos(angle)+max(10*sin(angle),-4*sin(angle))+1)];
        assert.ok(distance(point(p,7*sign,-20),hand)<=30,label+' arm stretch');
        assert.ok(distance(point(p,4*sign,0),ankle)<=46,label+' leg stretch');
        assert.ok(foot[1]<=0,label+' boot below ground');
    }
    if (!p.mounted && p.blade!==undefined) {
        checkBlade({grip:p.nearHand,angle:p.blade,length:p.length},label);
    }
}

function checkBlade({grip,angle:a,length:l},label) {
    // Measure the full bevel, including the two corners behind the point.
    const r=min(8,max(4,.122*l)),tip=l-min(12,l*.18);
    const metal=bladeProfile(l);
    const corners=[[tip,-r],[l,0],[tip,r],[-20,-3],[-20,3],[7,12],[7,-12],
        [metal.length,0],[metal.tip,-metal.r],[metal.tip,metal.r]];
    for (const [u,v] of corners) {
        const x=grip[0]+u*cos(a)-v*sin(a),y=grip[1]+u*sin(a)+v*cos(a);
        assert.ok(x>-110 && x<153 && y>-144 && y<.5,label+' blade at '+[x,y]);
    }
}

// Same base reach and extensions as PlayerController.attack_bounds().
const baseReach=JSON.parse(readFileSync('config/descent_professions.json','utf8')).professions.knight.tuning.attack_reach;
const extra={thrust:17,finisher:4,chain_5:7,charged:10};
for(const clip of strikes) {
    const {nearHand:[x,y],length,blade}=attackPose(clip,strikeKey(15));
    const metal=bladeProfile(length);
    assert.ok(metal.length<=74 && metal.r>=4,clip+' greatsword proportions');
    if(clip==='bell') {
        assert.ok(y+length*sin(blade)<=-86,'chime too low');
    } else {
        const reach=baseReach+(extra[clip]??0);
        assert.ok(abs(x+length*cos(blade)-reach)<=6,clip+' contact flash outside reach tolerance');
    }
}

function seam(a,b,label) {
    for (const field of ['hip','front','rear','nearHand','farHand']) {
        assert.ok(distance(a[field],b[field])<.001,label+' jumps at '+field);
    }
    for (const field of ['lean','fa','ra','length','bend','reach','wind','lift','nod']) {
        assert.ok(abs(a[field]-b[field])<.001,label+' jumps at '+field+' '+a[field]+' '+b[field]);
    }
    assert.ok(cos(a.blade-b.blade)>.9999,label+' blade jump');
}

function checkBackSwordHandoff(p,label) {
    const {grip,angle,length}=backSwordPose(p.hip,p.lean);
    assert.ok(p.mounted && p.bladeReveal===0,label+' blade appears before leaving the back');
    assert.ok(distance(p.nearHand,grip)<.001,label+' hand misses back grip');
    assert.ok(cos(p.blade-angle)>.9999,label+' blade angle jumps off the back');
    assert.ok(abs(p.length-length)<.001,label+' blade length jumps off the back');
}

for (const clip of ['run','stairs','start_run','brake']) {
    for (let i=0;i<24;i++) {
        const p=runPose(clip,i);
        check(p,clip+' '+i);
        if (clip!=='run' && clip!=='stairs') continue;
        const step=(clip==='run'?97.6:64)/24;
        for (const [sign,foot,angle] of [[-1,p.front,p.fa],[1,p.rear,p.ra]]) {
            const phase=(i+(sign===1?2:14))%24;
            if (phase>=10) continue;
            assert.ok(foot[1]===0,clip+' missing ground support');
            // The point in contact moves from heel to toe as the sole rolls.
            const pivot=angle<0?-4:10;
            const projected=foot[0]-sign*4+pivot*(cos(angle)-1)-3*sin(angle);
            const drift=projected+step*(phase-2)-5*step/(97.6/24);
            assert.ok(abs(drift)<.01,clip+' foot slip on frame '+i);
        }
    }
}
for (const clip of [...strikes,...stances]) {
    for (let i=0;i<=(strikeFrames-1)*10;i++) {
        const p=strikes.includes(clip) ? attackPose(clip,strikeKey(i/10)) :
            defensePose(clip,i/(10*(strikeFrames-1)));
        check(p,clip+' '+i/10);
    }
}
for (const clip of ['attack','bell','air_attack','draw_chain']) {
    checkBackSwordHandoff(attackPose(clip,2),clip);
}
checkBackSwordHandoff(attackPose('air_attack',10),'air recovery');
checkBackSwordHandoff(defensePose('charge',2/11),'charge draw');
checkBackSwordHandoff(defensePose('guard',2/6),'guard draw');
checkBackSwordHandoff(defensePose('sheathe',7/9),'sheathe');
for (const clip of ['attack','ready_slash','rising_cut','thrust','cleave','finisher','charged','chain_5','bell']) {
    seam(attackPose(clip,11),defensePose('sheathe',0),clip);
}
for (let i=1;i<5;i++) seam(attackPose('chain_'+i,11),attackPose('chain_'+(i+1),0),'chain '+i);
for (let i=10;i<strikeFrames;i++) seam(attackPose('draw_chain',strikeKey(i)),attackPose('chain_1',strikeKey(i)),'draw '+i);
for (const suffix of ['','_ready']) {
    seam(defensePose('charge'+suffix,1),attackPose('charged',0),'charge'+suffix);
    for (const clip of ['block','parry']) {
        for (const t of [0,1]) seam(defensePose('guard'+suffix,1),defensePose(clip,t),clip+' '+t);
    }
}
const gloves=JSON.parse(readFileSync('assets/descent/player/knight_gloves.json','utf8'));
for (let i=0;i<24;i++) {
    const t=i/23;
    for (const clip of ['hurt','hammer','interact','vault']) check(actionPose(clip,t),clip+' '+i);
    for (const wall of [false,true]) {
        const p=climbPose(wall,i);
        check(p,(wall?'wall ':'vine ')+i);
        if (i>=3 && i<=7) assert.deepEqual(p.farHand,[wall?11:0,-61]);
        if (i>=8 && i<23) {
            const q=climbPose(wall,i+1);
            for(const limb of i<16?['farHand','front']:['nearHand','rear']) {
                assert.ok(abs(q[limb][1]-p[limb][1]-40/16)<.001,'plant drift '+limb+' '+i);
            }
        }
    }
    check(traversePose(t),'traverse '+i);
    for (const clip of [...ballroomClips,'dance']) {
        const pose=ballroomPose(clip,t);
        check(pose,clip+' '+i);
        if (clip==='dance') continue;
        assert.deepEqual(gloves[clip][i],pose.farHand.map(Math.round));
        assert.ok(max(pose.front[1],pose.rear[1])>-.001,clip+' both feet airborne '+i);
    }
}
for (const [a,b] of [['offer','glide'],['glide','sway'],['sway','lead'],['lead','twirl'],['twirl','twirl']]) {
    const end=ballroomPose(a,1), start=ballroomPose(b,0);
    for (const part of ['hip','front','rear','nearHand','farHand']) {
        assert.ok(distance(end[part],start[part])<.001,a+' to '+b+' jumps at '+part);
    }
}
console.log('PASS  Physical blade profile and contact flash at frame 15');
console.log('PASS  Run and stair plants, greatsword reach, boots, blade clearance and transitions');
console.log('PASS  Reach, climb plants, traversal, recoil, vault, dance steps and clasp tracks');
