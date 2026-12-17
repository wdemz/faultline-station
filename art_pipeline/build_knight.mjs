// Original pixel animation for the knight. Run with Node 22.15+ from the project root.
// Coordinates are in world pixels relative to the soles. Draw in whole pixels so the
// same atlas works in the 640x360 viewport and the zoomed-in piano room.
import { writeFileSync } from 'node:fs';
import { deflateSync, crc32 } from 'node:zlib';
import { ballroomClips, ballroomPose, writeGloveTrack } from './knight_ballroom.mjs';
import { bladeProfile, strikes, strikeFrames, strikeKey, attackPose, backSwordPose, defensePose, sheathePose, sample } from './knight_attacks.mjs';

import { actionPose, climbPose, traversePose } from './knight_motion.mjs';
import { runPose } from './knight_run.mjs';

const { sin, cos, PI, round, floor, max, min, sqrt, hypot } = Math;
const tau = 2 * PI;
const W = 264, H = 150, X = 110, Y = 144, FRAMES = 24;
const clips = ['idle', 'run', 'jump', 'fall', 'land', 'double_jump', 'dash', 'wall', 'climb',
    'swing', 'hurt', 'death', 'interact', 'pickup', 'hammer',
    'vault', 'dance', 'bow', 'traverse', 'lever', 'stairs', 'mantle', ...ballroomClips, 'start_run', 'brake'];
const stances = ['charge', 'guard', 'block', 'parry', 'sheathe', 'charge_ready', 'guard_ready'];
// Reflected sky on black iron, warm ivory in direct light. Save the brightest
// cyan for the eye, the inlaid stones and a few pixels along the cutting edge.
const ink = '110f1b', night = '211b2b', deep = '302937', slate = '444052', steel = '655e6b';
const blue = '92858a', mist = 'c5afa0', silver = 'f3dfc0', white = 'fff8df';
const bronze = '754434', brass = 'b57a44', sun = 'edb766', light = 'ffde9c';
const wine = '441928', shade = '79252e', red = 'a63a37', fire = 'da6043';
const leather = '33212a', lining = '51343a', umber = '814637', skin = 'c17752', warm = 'f4ad72';
const teal = '127383', ice = '21e5ed', frost = 'd8ffff';

const mix = (a,b,t) => a + (b-a)*t;
const add = ([x,y],a,b) => [x+a,y+b];
const lerp = ([x,y],[u,v],t) => [mix(x,u,t),mix(y,v,t)];
const smooth = t => t*t*(3-2*t);
const frame = new Uint32Array(W*H);
let ox = 0, oy = 0, ca = 1, sa = 0;
function at([x,y], a=0) { ox=x; oy=y; ca=cos(a); sa=sin(a); }
function point(x,y) { return [round(ox+x*ca-y*sa)+X, round(oy+x*sa+y*ca)+Y]; }
function dot(x,y,c) {
    if (x<0 || x>=W || y<0 || y>=H) throw Error('Cell overflow '+[x-X,y-Y]);
    frame[y*W+x] = parseInt(c,16);
}
function line(c,...coords) {
    let [x,y] = point(coords[0],coords[1]);
    dot(x,y,c);
    for (let i=2; i<coords.length; i+=2) {
        const [u,v] = point(coords[i],coords[i+1]);
        const n = max(Math.abs(u-x), Math.abs(v-y));
        for (let j=1;j<=n;j++) dot(round(mix(x,u,j/n)),round(mix(y,v,j/n)),c);
        x=u; y=v;
    }
}
function poly(c,...coords) {
    const pts=[];
    for (let i=0; i<coords.length; i+=2) pts.push(point(coords[i],coords[i+1]));
    const ys=pts.map(p=>p[1]);
    for (let y=min(...ys); y<=max(...ys); y++) {
        const xs=[];
        let [u,v]=pts.at(-1);
        for (const [x,h] of pts) {
            if ((v>y)!=(h>y)) xs.push(round(mix(u,x,(y-v)/(h-v))));
            u=x; v=h;
        }
        xs.sort((a,b)=>a-b);
        for (let i=0;i<xs.length;i+=2) for(let x=xs[i];x<=xs[i+1];x++) dot(x,y,c);
    }
    line(c,...coords,coords[0],coords[1]);
}
function gem(x,y) {
    poly(bronze,x-2,y,x,y-3,x+2,y,x,y+3);
    poly(sun,x-1,y,x,y-2,x+1,y,x,y+2);
    line(ice,x,y-1,x,y+1); line(white,x,y-1);
}
function glint(x,y,s) {
    at([x,y]);
    line(ice,-s,0,s,0); line(ice,0,-s-1,0,s+1);
    line(white,-1,0,1,0); line(white,0,-2,0,2);
}

// A broken brow over a human face. Keep the eye a pixel cluster even when
// the helmet rolls: rotate its anchor, never resample the pupil or eyelid.
function helmet(head, angle, wave, back, expression) {
    at(head,angle);
    const tail=-16+2*wave;
    // The cropped crest hangs below the feathers, clear of the eye and grip.
    if(!back) {
        poly(ink,-6,-4,-14,-3,tail-3,1,tail+1,0,tail-1,5,-11,1,-12,6,-5,1);
        poly(shade,-7,-3,-14,-2,tail-1,0,-13,-1,tail+1,3,-10,0,-11,3,-6,0);
        line(red,-8,-2,-13,-2,tail,1); line(fire,-9,-2,-12,-2);
    }
    poly(ink,-10,1,-9,-5,-5,-9,1,-11,7,-8,11,-3,11,1,13,4,10,5,9,10,4,11,-4,7);
    if(back) {
        poly(steel,-9,1,-7,-6,1,-10,6,-7,10,-1,7,6,-5,6);
        poly(mist,-8,-2,-5,-7,1,-10,6,-7,9,-2,4,1,-5,2);
        poly(silver,-6,-5,1,-10,5,-7,4,-2,-3,-1);
        line(white,-5,-6,0,-9,4,-7);
        line(ink,2,-9,0,-5,3,-5,0,0);
        line(bronze,-7,2,-1,4,7,1);
        poly(night,-7,4,0,5,8,2,6,7,2,9,-5,7);
        line(steel,-5,5,-2,7,-2,6,2,8);
        for(const side of [-1,1]) {
            poly(ink,4*side,-2,8*side,-8,16*side,-11,11*side,-4,6*side,1);
            poly(brass,5*side,-2,9*side,-8,14*side,-10,10*side,-4,6*side,0);
            line(silver,6*side,-2,9*side,-7,13*side,-9);
            line(mist,6*side,0,10*side,-4);
        }
        return;
    }
    // Soot-dark hair, exposed cheek, stubble and a shut mouth.
    poly(deep,-8,-3,6,-5,4,2,1,4,-1,8,-7,5,-5,4,-9,5);
    poly(umber,-1,-3,9,-4,10,1,12,4,9,4,8,9,5,10,0,6);
    poly(skin,2,-3,9,-3,9,1,12,4,9,4,8,8,5,8,2,5);
    poly(warm,4,-2,8,-3,10,2,11,3,9,3,8,6,5,6,3,4);
    line(umber,3,3,6,4,8,3); line(silver,10,3,11,3);
    line(ink,6,6,9,6); line(warm,7,7,8,7);
    line(slate,3,8,6,10,8,9);
    poly(ink,-6,-2,5,-4,2,0,2,4,0,2,-1,6,-3,3,-5,6);
    line(steel,-6,0,-5,3,-3,1); line(blue,-1,-2,2,-3,1,0);
    // Cracked ivory shell and the raised lip of the visor.
    poly(ink,-9,-1,-8,-6,-3,-10,2,-11,8,-8,12,-3,13,-1,8,-2,1,-2,-4,1);
    poly(steel,-8,-2,-6,-7,1,-10,7,-7,11,-3,4,-4,-3,-1);
    poly(mist,-6,-5,-4,-8,1,-10,7,-7,11,-3,6,-5,0,-4);
    poly(silver,-4,-7,0,-10,5,-8,9,-5,4,-6,0,-5);
    line(white,-4,-8,0,-10,4,-9); line(silver,-3,-2,3,-4,8,-4,11,-2);
    line(ink,3,-10,1,-7,4,-7,2,-3);
    line(bronze,0,-7,1,-8); line(white,5,-7,4,-5);
    // A short raised peak leaves the brow shaded and the gaze unobstructed.
    poly(ink,4,-4,9,-10,12,-8,13,-3,10,-5,6,-2);
    poly(mist,5,-5,9,-9,11,-7,12,-5,10,-6,6,-3);
    line(silver,5,-5,9,-9,10,-8); line(white,7,-7,9,-9);
    // Keep the swept wing span. The lower feather has lost its tip.
    poly(ink,-1,-1,-6,-4,-9,-8,-19,-13,-10,-12,-4,-10,0,-5);
    poly(brass,-2,-2,-6,-5,-10,-9,-16,-12,-8,-11,-4,-9,-1,-5);
    poly(mist,-2,-3,-7,-6,-8,-9,-13,-11,-6,-9,-3,-6);
    line(silver,-13,-11,-8,-10,-4,-7,-3,-5);
    line(light,-15,-12,-7,-11,-3,-8);
    poly(ink,-3,0,-10,-2,-16,-6,-12,-5,-13,-7,-7,-6,-2,-4);
    line(mist,-13,-5,-8,-4,-5,-3); line(brass,-12,-6,-7,-5,-3,-2);
    poly(bronze,-6,-2,-3,-5,0,-2,0,3,-3,1);
    line(brass,-5,-2,-3,-4,-1,-2,-1,2); line(sun,-4,-2,-3,-3);
    const [x,y]=point(6,1);
    at([x-X,y-Y]);
    const intent=expression==='focus';
    line(skin,-3,-3,2,-3); line(umber,-3,-2,2,-2);
    line(ink,-3,intent?-3:-2,0,-2,2,-2);
    if(expression==='shut') {
        line(skin,-2,0,2,0);
        line(ink,-2,0,0,1,2,0);
    } else {
        line(ink,-3,-1,2,-1,2,0);
        line(silver,-2,0,-1,0); line(white,-1,0);
        line(ink,0,0,1,0,1,1); line(ice,0,0); line(teal,0,1);
        line(umber,-3,1,-1,1); line(skin,-2,2,1,2);
    }
}

// Two short pieces cut from the same mantle. The hem is pinned up on
// grips and turns. Draw it before either limb even in the rear view.
function cloak(p,wind,wave,lift,tuck) {
    at(p);
    const drift=min(1,wind);
    const x=round(-21-16*drift+wave*2+9*tuck);
    const y=round(mix(32-16*drift-.35*lift+wave*2,15+wave,tuck));
    const k=round(.56*x), h=round(.46*y-4*drift);
    poly(ink,4,-3,-6,-3,k-4,h-3,x-3,y-9,x+2,y-10,x-4,y+1,
        x+6,y-5,x+5,y-2,x+11,y-7,x+8,y+4,k+7,h+9,4,7);
    poly(wine,2,-2,-6,-2,k-3,h-2,x-1,y-10,x+4,y-11,x-2,y-1,x+6,y-7,
        x+6,y-4,x+13,y-9,x+10,y+1,k+6,h+8,3,6);
    poly(shade,-3,-2,k-3,h-2,x-1,y-10,x+5,y-12,x-1,y-2,x+8,y-8,k+4,h+3);
    poly(red,-5,-2,k-3,h-2,x+1,y-11,x+4,y-13,k+1,h+1,x+2,y-5,x+8,y-10,k+5,h+1);
    line(fire,-5,-2,k-3,h-2,x+2,y-12);
    line(red,0,6,k+4,h+6,x+10,y); line(bronze,x+1,y-4,x+5,y-7);
    if(tuck<.7) {
        // A dark scrap stitched across the stress fold, above the torn edge.
        at([p[0]+round(.78*x),p[1]+round(.69*y-2)]);
        poly(night,-4,2,-2,-3,3,-4,3,1,-1,4);
        poly(slate,-3,2,-2,-2,2,-3,2,1,-1,3);
        line(mist,-3,-2,-2,-1); line(brass,-2,2,-1,3); line(brass,2,-2,3,-1);
    }
}

function cuirass(p,angle,back,twist) {
    at(p,angle);
    poly(ink,-10,-22,-5,-28,5,-28,12,-21,8,-14,7,-8,10,3,-10,3,-8,-11);
    poly(leather,-8,-18,7,-21,6,-6,-7,-7);
    line(umber,-6,-12,-1,-13,4,-12);
    line(ink,-6,-10,-1,-11,5,-10);
    at(add(p,3*twist,0),angle+.12*twist);
    for(const h of [-15,-20]) {
        poly(ink,-8,h-3,10,h-4,9,h+2,4,h+6,-1,h+3,-8,h+4);
        poly(slate,-7,h-2,9,h-3,8,h+2,4,h+5,-1,h+2,-7,h+3);
        poly(steel,-2,h,8,h-2,7,h+2,4,h+4);
        line(blue,-5,h+2,0,h+1,4,h+5,8,h+1);
        line(mist,3,h+4,4,h+5,7,h+2);
    }
    line(bronze,8,-17,8,-15,6,-13); line(mist,6,-16,7,-17);
    at(add(p,-2*twist,0),angle-.17*twist);
    if(!back) {
        poly(ink,-2,-6,7,-6,6,9,4,6,0,12,-1,7);
        poly(shade,-1,-5,6,-6,5,6,4,4,1,9);
        line(red,1,-5,1,6,4,1); line(brass,4,4,1,9);
    }
    for(const h of [0,-5]) {
        poly(ink,-9,h,0,h,-2,h+5,-12,h+7);
        poly(slate,-8,h+1,-1,h+1,-3,h+4,-11,h+6);
        line(steel,-7,h+2,-2,h+1,-4,h+3);
        line(bronze,-10,h+6,-3,h+4); line(mist,-4,h+4,-2,h+3);
        line(blue,7,h+1,9,h+4);
    }
    poly(ink,-9,-10,9,-9,9,-4,-9,-5);
    line(umber,-8,-8,8,-7); line(leather,-8,-7,8,-6);
    line(brass,2,-8,6,-8,6,-5,2,-5,2,-8); line(sun,2,-8,3,-8);
    at(add(p,3*twist,0),angle+.08*twist);
    if(!back) {
        poly(ink,1,-18,4,-22,7,-18,4,-14);
        gem(4,-18);
    } else {
        poly(leather,-7,-21,5,-20,5,-13,0,-10,-8,-13);
        line(brass,-6,-19,3,-14); line(umber,-5,-16,3,-12);
    }
    // Low scarf leaves the jaw free, even when the shoulders turn.
    poly(ink,-11,-22,-12,-29,-4,-28,7,-27,11,-25,9,-21,5,-19,-3,-20);
    poly(wine,-10,-23,-11,-28,7,-26,10,-25,8,-22,5,-20,-3,-21);
    poly(red,-10,-27,4,-24,9,-25,7,-23,3,-22,-6,-24);
    line(fire,-9,-27,0,-24,5,-24); line(shade,-5,-23,4,-21,8,-23);
}
function shoulder(p,far) {
    at(p);
    if(far) {
        poly(ink,-3,-5,3,-6,7,-3,10,4,5,3,4,6,0,4);
        poly(slate,-2,-4,3,-5,6,-2,8,3,5,2,4,4,0,3);
        line(blue,1,-5,4,-4,7,0); line(brass,4,3,6,2,8,3);
        return;
    }
    poly(ink,-11,5,-10,-1,-7,-6,-2,-8,3,-7,6,-3,5,4,1,8,-6,6,-9,7);
    poly(slate,-10,4,-9,0,-6,-5,-2,-7,2,-6,5,-3,4,3,1,7,-6,5);
    poly(steel,-9,0,-6,-5,-2,-7,2,-6,4,-4,-2,-4);
    line(blue,-8,-2,-6,-5,-2,-7,2,-6); line(silver,-3,-7,0,-7);
    line(mist,-6,-3,-4,-5,-3,-5); line(night,-5,-3,-4,-4,-3,-3);
    line(bronze,-10,1,-8,0,-6,1); line(mist,-3,4,1,7,3,4);
    // Two turns of salvaged bell rope hold the dented cap on the near arm.
    for(const h of [0,5]) {
        line(ink,-10,h+2,3,h-5,5,h-5);
        line(bronze,-10,h+1,3,h-6,5,h-5);
        line(brass,-10,h,3,h-6,5,h-6);
        line(sun,-8,h,-6,h-1); line(sun,-4,h-2,-2,h-3);
        line(light,0,h-4,2,h-5);
    }
    line(brass,-10,5,-11,8); line(sun,-9,5,-9,7);
}
function joint(a,b,len,side) {
    const dx=b[0]-a[0], dy=b[1]-a[1], d=max(1,hypot(dx,dy));
    const h=sqrt(max(0,len*len-d*d/4))*side;
    return add(lerp(a,b,0.5),dy/d*h,-dx/d*h);
}
// A padded sleeve reaches the hinge. Only the outside of the forearm
// and shin carry steel; the joints stay soft on the inside of a bend.
function plate(a,b,r,far,armored=true) {
    const dx=b[0]-a[0], dy=b[1]-a[1], d=hypot(dx,dy);
    at(a,Math.atan2(-dx,dy));
    poly(ink,-r,-1,r-1,-1,r,3,r-2,d+1,1-r,d+1,-r,3);
    poly(far?night:leather,1-r,0,r-2,0,r-1,3,r-2,d,-r+2,d,1-r,3);
    if(!armored) {
        poly(far?deep:lining,0,2,r-1,3,r-2,d-4,0,d-6,-1,d*.5);
        line(ink,2-r,d*.6,r-2,d*.42);
        line(far?leather:umber,2-r,d*.6+1,r-2,d*.42+1);
        line(far?slate:steel,r-1,4,r-2,d*.4);
        line(far?deep:slate,1-r,4,2-r,d*.55);
        return;
    }
    poly(far?deep:slate,1-r,5,0,2,r-1,4,r-2,d-3,0,d-2,2-r,d-3);
    poly(far?slate:steel,0,3,r-1,4,r-2,d-4,0,d-3);
    line(far?steel:mist,1-r,5,0,2,2,3); line(far?slate:blue,1,4,1,d*.67);
    line(far?steel:blue,1-r,6,2-r,d-5);
    line(bronze,2-r,d-3,0,d-2,r-2,d-3);
    if(!far) {
        line(mist,0,d-3,r-2,d-4); line(umber,2-r,d-4,-1,d-5);
    }
}
function leg(hip,sole,far,angle,fold=1) {
    // The planted boot pivots on its toe or heel without piercing the floor.
    const ankle=add(sole,0,-max(4,3*cos(angle)+max(10*sin(angle),-4*sin(angle))+1));
    // Ease into full extension so one pixel of breath does not snap a knee.
    const span=hypot(ankle[0]-hip[0],ankle[1]-hip[1]);
    const knee=joint(hip,ankle,23,fold*mix(1,0.28,smooth(min(1,max(0,(span-41)/4)))));
    plate(hip,knee,5,far,false);
    plate(knee,ankle,4,far);
    at(knee);
    poly(ink,-5,-5,0,-3,5,-6,5,-1,2,3,-1,6,-4,2);
    poly(far?deep:slate,-4,-4,0,-2,4,-4,4,-1,1,3,-1,5,-3,1);
    poly(far?slate:steel,1,-2,4,-4,3,0,0,3);
    line(far?blue:silver,-4,-4,0,-2,4,-5);
    poly(far?steel:mist,-3,-3,0,-1,4,-4,-1,4);
    line(far?blue:silver,0,-1,-1,4); line(brass,-3,1,-1,4);
    // The kneecap takes the ground first. A crescent of old rust
    // borders the fresh scrape on its leading ridge.
    line(umber,1,1,3,-2,4,-1); line(far?steel:silver,0,1,2,-1);
    line(far?slate:steel,-3,-1,-2,1);
    at(ankle,angle);
    poly(ink,-4,-3,2,-5,4,-1,10,3,-4,3);
    poly(far?night:deep,-3,-3,2,-4,3,0,8,2,-3,2);
    line(far?steel:mist,-3,-2,1,-4,3,-1,8,2);
    line(far?slate:steel,-2,1,1,1,3,0); line(slate,-3,-1,-1,-2);
    line(far?deep:brass,-3,-3,1,-4,3,-1);
    line(far?steel:mist,4,1,6,0,8,2);
    line(umber,-3,2,2,2,4,1,8,2); line(brass,5,1,7,2);
}
function arm(base,hand,far,bend) {
    const elbow = joint(base,hand,15,bend);
    plate(base,elbow,4,far,false);
    plate(elbow,hand,4,far);
    at(elbow);
    poly(ink,-3,-1,0,-3,3,-2,3,1,1,3,-3,2);
    poly(far?night:leather,-2,-1,0,-2,2,-1,2,1,0,2,-2,1);
    line(far?slate:umber,-2,-1,0,-2,1,-1);
    shoulder(base,far);
}
function glove(p,far) {
    at(p);
    poly(ink,-3,-2,1,-3,3,-1,3,1,1,3,-2,2);
    poly(far?deep:slate,-2,-1,0,-2,2,-1,2,1,-1,2);
    line(far?steel:mist,-2,-1,0,-2,2,-1);
    line(far?slate:blue,0,0,2,0);
    line(umber,-2,0,-1,2,1,2); line(far?blue:silver,-1,-1,0,-2,1,-2);
    line(far?steel:mist,2,-1,2,0);
}

function swordHilt() {
    poly(ink,-17,-2,6,-2,6,2,-17,2);
    line(leather,-16,0,4,0);
    for(let i=-14;i<4;i+=4)line(umber,i-1,1,i,-1);
    poly(bronze,-18,-2,-15,-3,-15,2,-17,3,-19,1);
    line(sun,-18,1,-18,-1,-16,-2);
    for(const d of [-1,1]) {
        poly(ink,3,0,3,6*d,1,10*d,6,9*d,8,0);
        poly(bronze,4,d,4,6*d,3,9*d,5,8*d,7,d);
        line(brass,5,2*d,5,7*d,3,8*d); line(sun,6,4*d,5,7*d);
    }
    gem(6,0);
}

// The hand track gives the reach of the cut. Let the last few pixels
// of that reach be carried by a hard-edged flash beyond the worn point.
function sword(p,a,reach,heat,flash,heavy) {
    at(p,a);
    const {length:l,r,tip}=bladeProfile(reach);
    const rim=[silver,frost,light,'ff9565'][heat];
    if(flash>0) {
        const end=l+flash*(reach-l);
        poly(heavy?'ffb15b':'76edfc',tip,-3,end,0,tip,3);
        line(white,l-2,0,end,0);
    }
    // Cut two nicks directly into the silhouette; let the scene show through.
    const chips=l>43, low=round(tip*.59), high=round(tip*.83);
    const edge=(d,offset)=>{
        const m=d<0?high:low, y=(r-offset)*d;
        return [[8,y],...(chips?[[m-2,y],[m,y-2*d],[m+2,y]]:[]),[tip,y],[l-offset*2,0]];
    };
    const outline=offset=>[...edge(-1,offset),...edge(1,offset).reverse()].flat();
    poly(ink,...outline(0));
    poly(slate,...outline(1));
    poly(deep,9,0,l-4,0,tip-2,r-3,9,r-3);
    for(const d of [-1,1]) {
        line(d<0?mist:blue,...edge(d,2).flat());
        line(d<0?rim:mist,...edge(d,1).flat());
    }
    line(heat?rim:steel,9,0,tip,0,l-4,0);
    if(chips) {
        line(steel,low-5,1,low-2,-2); line(bronze,low-4,1,low-2,-1);
        line(silver,high-3,1-r,high-2,1-r);
    }
    swordHilt();
}

// Sample the swept edge itself. A short, tapered ribbon follows the last
// few poses, so a rising cut and a descending cut leave opposite arcs.
function trail(clip,n) {
    if(n<4.7 || n>8.6) return;
    const heavy=['charged','chain_5','finisher'].includes(clip);
    const colors=heavy?['88b32738','ccfa643b','ffb15b','fffcde']:['7229678b','b91cb7cb','76edfc','efffff'];
    const end=min(7.7,n), start=max(4.5,n-(heavy?2.0:1.6)), layer=[];
    at([0,0]);
    if(clip==='thrust') {
        const {nearHand:[x,y],length:l}=attackPose(clip,n);
        const tip=x+l, d=sin((n-4.7)*PI/3.9);
        for(const side of [-1,1]) {
            const h=(12+side*2)*d*side;
            poly(colors[1],32,y+h,tip-30,y+h*.7,tip+6,y+1,tip-34,y+h*.45);
            line(frost,55,y+h,tip-30,y+h*.7,tip+6,y+1);
            line(ice,8,y+1.45*h,33,y+1.42*h,50,y+1.44*h);
        }
    }
    for(let i=0;i<=34;i++) {
        const t=i/34, k=mix(start,end,t);
        const {nearHand:[x,y],blade:a,length:l}=attackPose(clip,k);
        // Flatten the perspective near the floor and curve the crown of
        // overhead swings smoothly instead of chopping off the upper arc.
        const pos=r=>{
            const px=x+cos(a)*r, py=y+sin(a)*r;
            const arc=min(1,((px-10)/102)**2);
            const top=-142+24*arc, bottom=-2-5*arc;
            return [px,py<top+12?top+12*Math.exp((py-top-12)/12):
                py>bottom-8?bottom-8*Math.exp((bottom-8-py)/8):py];
        };
        const strength=sin(t*PI)*(.15+.85*t)*min(1,(8.6-n)*0.6);
        const depth=min(l*.77,(heavy?49:32)*strength);
        const edge=l+min(6,depth*.4);
        const broken=1+0.17*sin(12*t+3*n)+0.09*sin(31*t);
        layer.push([pos(edge),pos(edge-depth*.16),pos(edge-depth*.46),
            pos(edge-depth*broken),pos(edge-depth*1.18),pos(edge-depth*1.28)]);
    }
    for(const [outer,inner,c] of [[0,3,0],[0,2,1],[0,1,2]]) {
        poly(colors[c],...layer.flatMap(v=>v[outer]),...layer.toReversed().flatMap(v=>v[inner]));
    }
    line(colors[3],...layer.slice(8).flatMap(v=>v[0]));
    line(colors[2],...layer.slice(11,21).flatMap(v=>v[4]));
    line(colors[1],...layer.slice(24,31).flatMap(v=>v[5]));
    for(let i=3;i<31;i+=4) {
        const [x,y]=layer[i][4];
        const u=sin(1.87*i+n),v=cos(3.61*i+n);
        line(i%3?colors[2]:colors[3],x+5*u,min(-1,max(-142,y+6*v)),
            x+7*u,min(-1,max(-142,y+8*v)));
    }
    if(n>=5.9 && n<=7.9) {
        const {nearHand:[x,y],blade:a,length:l}=attackPose(clip,6);
        const tx=x+l*cos(a),ty=y+l*sin(a),t=(n-6)/2;
        for(let i=0;i<9;i++) {
            const dx=(i%3===1?1:-1)*(i%4+2),dy=-1-i%5;
            const x1=min(151,tx+dx*(1+6*t)), y1=ty+dy*(1+7*t)+9*t*t;
            line(i%2?colors[2]:colors[3],x1,y1,x1-dx*(1-t),y1-dy*(1-t));
        }
        if (n<6.5) glint(tx,ty,heavy?6:4);
    }
    if(heavy && n>=6 && n<8.5) {
        at([0,0]);
        const t=(n-6)/2.5, d=30+32*t;
        for(const x of [67,96,116]) {
            const h=(x===96?30:18)*(1-t);
            poly(colors[1],x-d,-1,x-8,-4,x+7,-h,x,-4,x+d*.5,-1);
            line(colors[3],x-d,-1,x,-2,x+5,-h*.6);
        }
    }
}

function impact(clip,t) {
    if(t>.84) return;
    const perfect=clip==='parry', x=29, y=-70, r=perfect?37:19;
    at([x,y]);
    for(let i=0;i<(perfect?13:7);i++){
        const a=i*2.4, d=r*(.61+.13*(i%4)), k=t*.9;
        const p=d*(.3+.7*t);
        line(i%3?sun:white,cos(a)*d*k,sin(a)*d*k,cos(a)*p,sin(a)*p);
        line(i%2?fire:light,cos(a)*p*1.4,sin(a)*p*1.4);
    }
    if(t<.45) glint(x,y,round((perfect?10:6)*(1-t*2)));
}
function mallet(p,a) {
    at(p,a);
    poly(ink,-5,-2,14,-2,14,2,-5,2);
    line(brass,-4,0,14,0); line(light,-4,-1,13,-1);
    poly(ink,10,-6,17,-6,17,6,10,6);
    poly(steel,11,-5,16,-5,16,5,11,5);
    line(silver,11,-5,16,-5,16,4); line(blue,14,-4,14,4);
    line(brass,11,0,16,0); gem(13,0);
}

// The bell's lower rim is 86 px above the player. The ascending wave reaches
// it across the full width of the tower's interaction area.
function chime(n) {
    at([0,0]);
    if (n>=4.8 && n<6) {
        poly(ice,26,-11,48,-23,63,-41,59,-30,41,-16);
        line(white,43,-18,55,-29,65,-45);
    } else if (n>=6 && n<7.6) {
        const y=-85-6*(n-6);
        poly(teal,-12,y,13,y-5,51,y-7,79,y-4,92,y+1,67,y+3,33,y);
        poly(ice,-12,y,18,y-5,60,y-5,84,y-1,45,y+2,22,y+1);
        line(frost,-9,y,20,y-5,58,y-6,87,y);
        line(white,0,y,27,y-3,53,y-3,74,y-1);
        line(ice,11,y+4,45,y+5,75,y+3);
        glint(24,y,3); glint(64,y+1,2);
    } else if (n>=7.6 && n<8.7) {
        glint(30,-94,2); glint(58,-96,1);
    }
}

// Two-link limbs are posed by hands and soles. A planted boot moves backwards
// at world speed through the support portion of the cycle.
function pose(clip,index) {
    const attacking=strikes.includes(clip);
    const stance=stances.includes(clip);
    const t=index/((attacking || stance?strikeFrames:FRAMES)-1);
    const n=attacking?strikeKey(index):t*11;
    const phase=index/FRAMES;
    const u=attacking||stance?t:phase;
    const s=sin(t*PI), b=sin(u*tau), c=cos(u*tau);
    const breath=0.85*b;
    let hip=[0,-49], lean=0.025, nod=0, rear=[7,0], front=[-8,0], fa=0, ra=0;
    let nearHand=[-5,-41+breath], farHand=[12,-42+breath];
    let wind=0.06, wave=b, lift=0, back=false, bend=-0.9, reach=-0.9;
    let frontFold=0.9, rearFold=0.93;
    let twist=0;
    let blade, length, bladeReveal, hammer, faint=false, mounted=false;
    if (clip==='idle') {
        // Offset the motion of the wrist and the trailing cloth from the breath.
        lean+=c*0.012; nod=0.07+sin(u*tau-0.4)*0.032; hip[1]+=breath;
        front=[-9,0]; rear=[9,0];
        nearHand=[-8+0.8*c,-42+breath]; farHand=[13+0.6*c,-46+breath];
        wave=sin(u*tau-0.7); wind+=0.04*sin(2*u*tau);
    } else if (['run','stairs','start_run','brake'].includes(clip)) {
        ({hip,lean,nod,front,rear,fa,ra,nearHand,farHand,wind,wave,lift,bend,reach,
            frontFold,rearFold}=runPose(clip,index));
    } else if (['jump','double_jump','fall'].includes(clip)) {
        const down=clip==='fall';
        const fold=down?0.75-0.72*t:0.35+0.4*t+0.28*s;
        lean=down?0.2-0.14*t:0.32-0.12*t;
        nod=down?-0.08+0.28*t:-0.18;
        hip=[-2,-46+fold*3]; front=[-9-9*fold,-2-fold*9]; fa=0.78*fold;
        rear=[8+fold*8,-1-fold*21]; ra=-0.3*fold;
        wind=down?0.8-0.3*t:0.85; lift=down?2+19*t:2; wave=b*0.8;
        nearHand=down?[-22,-56-8*s]:[-16-6*t,-42-14*t];
        farHand=down?[22+11*s,-68+19*t]:[23,-64-9*s-4*t];
        if (down) {
            // Match the last rising frame at the apex and the landing stance at contact.
            const settle=smooth(t);
            nearHand=lerp(nearHand,[-10,-41],settle);
            farHand=lerp(farHand,[16,-45],settle);
            wind=0.85-0.54*settle; lift=2+11*s;
            nod=mix(-0.18,0.12,settle);
        }
        if(clip==='double_jump') {
            nearHand=[-22,-52-22*s]; farHand=[28,-53-22*s];
            lift=8*s; wind=0.85;
            for (const side of [-1,1]) {
                at([0,0]);
                const x=side*(9+23*t),y=-6-19*s;
                poly(teal,side*5,-3, x,y,x-side*4,y+6);
                line(frost,side*6,-4,x,y-1); line(ice,x-side*5,y+8,side*9,-3);
                glint(x+side*5,y+6,1);
            }
        }
    } else if (clip==='land') {
        const k=sample([.12,.67,1,.86,.55,.31,.12,0],t*7);
        hip=[-5*k,-49+17*k]; lean=.037+.55*k; nod=.058-.29*k;
        front=[-9-4*k,0]; rear=[9+6*k,0];
        nearHand=[-7-12*k,-42+4*k]; farHand=[14+17*k,-46+3*k];
        wind=.06+.31*k; lift=k*8;
    } else if (clip==='dash') {
        const k=0.6+0.4*s;
        lean=0.99*k; hip=[-6,-41+10*k]; nod=-0.42;
        front=[-26,-3]; rear=[14,-2]; fa=0.64;
        nearHand=[-15,-37+6*k]; farHand=[24,-47+5*k];
        wind=1.22; wave=b*1.1; lift=5;
        at([0,0]);
        for(let j=0;j<6;j++) {
            const x=-24-((7*n+13*j)%42), y=-6-10*j;
            line(j%2?ice:blue,x,y,x+9+j*2,y); line(white,x+6,y,x+11,y);
        }
    } else if (['climb','wall','traverse'].includes(clip)) {
        const data=clip==='traverse'?traversePose(t):climbPose(clip==='wall',index);
        ({hip,lean,nod,front,rear,fa,ra,nearHand,farHand,wind,lift,bend,reach,frontFold,rearFold,back}=data);
    } else if (clip==='lever') {
        const pull=smooth(t);
        back=true; hip=[1-6*s,-25+7*pull]; lean=-.26*s; nod=-.25;
        nearHand=[-4,-61]; farHand=[17+20*sin(-.52-1.74*t),-57-20*cos(-.52-1.74*t)];
        front=[-9-6*s,-9+5*t];rear=[6+4*s,-15+4*t];
        frontFold=-.8; rearFold=.81; bend=.8; lift=18;
    } else if (clip==='mantle') {
        // Match the hands to the lip until the forward leg bears the weight.
        const h=-41+40*t, release=smooth(min(1,max(0,(t-0.33)/0.67)));
        hip=[-7*s,-37+8*s-12*release]; lean=0.03+0.84*s; nod=-0.21;
        nearHand=lerp([1,h],[-5,-41],release);
        farHand=lerp([10,h],[12,-42],release);
        rear=[8,min(-18*s,h*t)]; front=[-8,-5*(1-t)]; fa=0.42*(1-t);
        wind=0.22+0.3*s; lift=5*s;
    } else if(clip==='swing') {
        // Pull the knees up and lean behind the grip, keeping the palm on
        // the original rope handle 61 px above the gameplay pivot.
        hip=[-10+3*b,-20+2*c]; lean=-0.17-b*0.12; nod=-0.08;
        front=[3+6*b,-6-3*c]; rear=[14+8*b,-8+4*c]; fa=0.4;
        nearHand=[0,-54]; farHand=[0,-61]; bend=-1; reach=-0.8; wind=0.46; lift=11+4*b;
    } else if(attacking || stance) {
        const data=attacking?attackPose(clip,n):clip==='sheathe'?sheathePose(t):defensePose(clip,t);
        ({hip,lean,nod,front,rear,fa,ra,nearHand,farHand,blade,length,bladeReveal,
            wind,lift,bend,reach,mounted,back=false,twist=0}=data);
    } else if (['hammer','interact','hurt','vault'].includes(clip)) {
        ({hip,lean,nod,front,rear,fa,ra,nearHand,farHand,wind,wave,lift,bend,reach,hammer,twist}=actionPose(clip,t));
    } else if(clip==='death') {
        faint=n>=5;
        const k=1, fall=smooth(min(1,t*1.36));
        hip=[-3,-49+6*k+30*fall]; lean=-0.36*k+1.86*fall; nod=-0.1+0.43*fall;
        front=[-10-30*fall,0]; rear=[8-43*fall,-4*fall];
        frontFold=0.9-1.45*fall; rearFold=0.93-1.24*fall;
        bend=-0.9+1.1*fall; reach=-0.9+1.26*fall;
        nearHand=[-1+24*fall,-53+49*fall];
        farHand=[10+26*fall,-51+46*fall]; wind=0.38+0.67*fall; lift=22*fall;
    } else if (clip==='pickup') {
        hip=[-6*s,-49+32*s]; lean=0.03+0.98*s;
        nearHand=[-5+18*s,-41+36*s-2*sin(PI*s)]; farHand=[12+12*s,-42+23*s]; lift=14*s;
        if(n>=5 && n<=10) glint(13,-8-6*(n-5),2);
    } else if (clip==='dance' || clip==='bow' || ballroomClips.includes(clip)) {
        ({hip,lean,nod,rear,front,fa,ra,nearHand,farHand,wind,wave,lift,bend,reach,twist=0,back=false,frontFold=.9,rearFold=.93}=ballroomPose(clip,t));
    }
    const move=(a,h)=>add(hip,a*cos(lean)-h*sin(lean),a*sin(lean)+h*cos(lean));
    const head=move(1,-33), near=move(-7,-20), far=move(7,-20);
    // The rising trail passes behind the visor. Its return crosses the boots.
    if (clip==='bell') chime(n);
    else if (attacking) trail(clip,n);
    const grip=['climb','wall','traverse','lever','swing'].includes(clip);
    const duet=ballroomClips.includes(clip) || clip==='dance' || clip==='bow';
    const curled=['vault','mantle','pickup','death'].includes(clip);
    const tuck=grip||back ? 1 : duet ? .75 : curled ? min(1,max(0,lean*1.3)) : 0;
    if(mounted || (blade===undefined && !back && !grip && !duet)) {
        // Only the back grip is visible. Draw the mount behind both arms.
        const {grip:handle,angle}=backSwordPose(hip,lean);
        at(hip,lean);
        poly(ink,-24,-27,-19,-29,-5,-19,-7,-14);
        line(umber,-22,-26,-7,-17);
        // Belt the grip flat against the upper back on a vault. Keep
        // the authored handoff point when the knight draws or sheathes.
        const tension=mounted ? 0 : tuck;
        at(lerp(handle,move(-12,-20),tension),angle+.48*tension);
        poly(ink,-16,-2,4,-2,4,2,-16,2);
        line(umber,-15,0,3,0);
        for(let i=-12;i<=0;i+=4) line(bronze,i-1,1,i,-1);
        line(brass,-16,-1,-16,1); line(sun,-16,-1);
        poly(ink,2,-5,5,-6,6,6,2,5);
        line(brass,3,-4,4,4); line(mist,3,-4,4,-5);
    }
    cloak(move(-5,-23),wind,wave,lift,tuck);
    leg(move(4,0),rear,true,ra,rearFold);
    leg(move(-4,0),front,false,fa,frontFold);
    arm(far,farHand,true,reach); glove(farHand,true);
    if (ballroomClips.includes(clip)) {
        // Open gauntlet, with the fingertips catching the light at the clasp.
        at(farHand,clip==='twirl'?-0.7:-0.23);
        line(ink,1,2,5,0,5,-1,1,-1);
        line(mist,-1,0,3,0,4,-1); line(light,0,1,3,1);
    }
    cuirass(hip,lean,back,twist);
    const closed=faint || (clip==='hurt' && index<9) || (clip==='bow' && s>.8)
        || (clip==='idle' && index===18);
    helmet(head,lean*.63+nod,wave,back,closed?'shut':attacking||stance?'focus':'rest');
    if(!mounted && blade!==undefined) {
        const heat=clip==='charged'?3:clip.startsWith('charge')?floor(t*3):0;
        const flash=attacking?max(0,1-Math.abs(n-6)/1.6):0;
        sword(nearHand,blade,mix(20,length,smooth(bladeReveal)),heat,flash,
            ['charged','chain_5','finisher'].includes(clip));
        glove(farHand,true);
    }
    if(clip==='block'||clip==='parry') impact(clip,t);
    if(hammer!==undefined) mallet(nearHand,hammer);
    arm(near,nearHand,false,bend); glove(nearHand,false);
    if (['climb','wall','traverse','lever'].includes(clip)) {
        // Keep the leading forearm readable against the helmet and mantle.
        plate(joint(far,farHand,15,reach),farHand,4,true);
        glove(farHand,false);
        at(farHand);
        line(sun,-2,-2,1,-2); line(light,0,-2,1,-2);
    }
    if (clip==='hammer' && (index===11 || index===12)) glint(31,-36,3);
}

// PNG writer, RGBA with no filtering, one independently addressable row per clip.
function chunk(name, bytes) {
    const data=Buffer.concat([Buffer.from(name),bytes]);
    const header=Buffer.alloc(4), crc=Buffer.alloc(4);
    header.writeUInt32BE(bytes.length);
    crc.writeUInt32BE(crc32(data));
    return Buffer.concat([header,data,crc]);
}
function writePNG(path,width,height,pixel) {
    const ihdr=Buffer.alloc(13);
    ihdr.writeUInt32BE(width); ihdr.writeUInt32BE(height,4);
    ihdr[8]=8; ihdr[9]=6;
    const rgba=Buffer.alloc((width*4+1)*height);
    for(let y=0;y<height;y++) for(let x=0;x<width;x++) {
        const rgb=pixel(x,y);
        // Six digits are opaque. A leading alpha byte is used only by
        // the translucent edge trails so room light shows through.
        if(rgb) rgba.writeUInt32BE((rgb&0xffffff)*256+((rgb>>>24)||255),(width*4+1)*y+1+x*4);
    }
    writeFileSync(path,Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),
        chunk('IHDR',ihdr),chunk('IDAT',deflateSync(rgba,{level:9})),chunk('IEND',Buffer.alloc(0))]));
}
// Only the broad strokes need the full canvas. Keep the common poses compact.
function sheet(name, rows, w, h, footX, footY, vertical=false) {
    const count=vertical?strikeFrames:FRAMES;
    const atlas=[];
    const left=X-footX, top=Y-footY;
    for(const clip of rows) {
        for(let n=0;n<count;n++) {
            frame.fill(0);
            try {
                pose(clip,n);
            } catch (err) {
                throw Error(clip+' '+n+': '+err.message,{cause:err});
            }
            if(frame.some((color,i)=>color && (i%W<left || i%W>=left+w || floor(i/W)<top || floor(i/W)>=top+h)))
                throw Error('Pose exceeds atlas bounds: '+clip+' '+n);
            atlas.push(frame.slice());
        }
    }
    // Pack attacks vertically to keep both dimensions under 4096 px.
    const columns=vertical?rows.length:count, lines=vertical?count:rows.length;
    writePNG('assets/descent/player/'+name+'.png',columns*w,lines*h,(x,y)=>{
        const col=floor(x/w), row=floor(y/h);
        const cell=vertical?col*count+row:row*count+col;
        return atlas[cell][(top+y%h)*W+left+x%w];
    });
}
sheet('knight', clips, 144, 112, 90, 104);
sheet('knight_stances', stances, W, H, X, Y, true);
sheet('knight_strikes', strikes, W, H, X, Y, true);
writeGloveTrack(FRAMES);

