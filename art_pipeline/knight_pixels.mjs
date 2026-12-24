// Original pixel animation for the knight. Run with Node 22.15+ from the project root.
// Coordinates are in world pixels relative to the soles. Draw in whole pixels so the
// same atlas works in the 640x360 viewport and the zoomed-in piano room.
import { ballroomClips, ballroomPose } from './knight_ballroom.mjs';
import { bladeProfile, strikes, strikeFrames, strikeKey, attackPose, backSwordPose, defensePose, sheathePose, sample } from './knight_attacks.mjs';

import { actionPose, climbPose, traversePose } from './knight_motion.mjs';
import { runPose } from './knight_run.mjs';
import { moves, weaponPose } from './weapon_moves.mjs';
import { rad, turn, stamp, sampleKeys } from './pcg/rig.mjs';

const { sin, cos, PI, round, floor, max, min, sqrt, hypot } = Math;
const tau = 2 * PI;
const W = 264, H = 150, X = 110, Y = 144, FRAMES = 24;
const clips = ['idle', 'run', 'jump', 'fall', 'land', 'double_jump', 'dash', 'wall', 'climb',
    'swing', 'hurt', 'death', 'interact', 'pickup', 'hammer',
    'vault', 'dance', 'bow', 'traverse', 'lever', 'stairs', 'mantle', ...ballroomClips, 'start_run', 'brake'];
const stances = ['charge', 'guard', 'block', 'parry', 'sheathe', 'charge_ready', 'guard_ready'];
// Reflected sky on black iron, warm ivory in direct light. Save the brightest
// cyan for the eye, the inlaid stones and a few pixels along the cutting edge.
const ink = '110f1b', night = '19162b', deep = '282440', slate = '464060', steel = '6d6888';
const blue = '9791b4', mist = 'cac5da', silver = 'f3dfc0', white = 'fff8df';
const bronze = '754434', brass = 'b57a44', sun = 'edb766', light = 'ffde9c';
const wine = '441928', shade = '79252e', red = 'b6203b', fire = 'da6043';
const leather = '33212a', umber = '814637', skin = 'c17752', warm = 'f4ad72';
const teal = '127383', ice = '21e5ed', frost = 'd8ffff';

const mix = (a,b,t) => a + (b-a)*t;
const add = ([x,y],a,b) => [x+a,y+b];
const lerp = ([x,y],[u,v],t) => [mix(x,u,t),mix(y,v,t)];
const smooth = t => t*t*(3-2*t);
const frame = new Uint32Array(W*H);
let overflow=false;
let ox = 0, oy = 0, ca = 1, sa = 0;
function at([x,y], a=0) { ox=x; oy=y; ca=cos(a); sa=sin(a); }
function point(x,y) { return [round(ox+x*ca-y*sa)+X, round(oy+x*sa+y*ca)+Y]; }
function dot(x,y,c) {
    if (x<0 || x>=W || y<0 || y>=H) { overflow=true; return; }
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

// The flame stays in world space as the skull tilts. The core is attached
// behind the ear. Waves and cinders travel outwards along the same stream.
const pearl='ddd9ef', lilac='a69fc8', indigo='39345d', silk='ed4550';
function soul(origin,phase,wind,life,back,top) {
    if(life<=0) return;
    at([0,0]);
    const drift=min(1,wind), time=phase*tau;
    const span=(back?23:32+21*drift+3*sin(time))*life;
    const stream=(u,offset=0)=>{
        const wobble=sin(9*u-2*time)*3+sin(16*u-3*time)*1.65;
        const x=origin[0]-span*u+1.5*sin(9*u-2*time)*u;
        const y=origin[1]+life*(u*(-13+2*drift)+wobble*(.38+u)+offset);
        // Ease wisps away from the frame edge without flattening the tips.
        const height=y-top;
        return [x,height<7?top+7*Math.exp((height-7)/7):min(-2,y)];
    };
    function tongue(a,b,shift,curve,width,color) {
        const left=[],right=[];
        for(let j=0;j<=18;j++) {
            const v=j/18, u=mix(a,b,v), r=width*(1-v)*(.93+.18*sin(15*u-2*time));
            const k=shift*v+curve*sin(PI*v);
            left.push(stream(u,k-r)); right.unshift(stream(u,k+r));
        }
        poly(color,...left.flat(),...right.flat());
    }
    // Use only vacant pixels for the two translucent outer bands.
    for(let i=0;i<32;i++) {
        const u=i/32, [x,y]=stream(u);
        const radius=round((10-6*u)*life);
        for(let dx=-radius;dx<=radius;dx++) for(let dy=-radius;dy<=radius;dy++) {
            const d=hypot(dx,dy);
            const px=round(x)+dx, py=round(y)+dy;
            if(d>radius || py<top || py>=0 || px< -88 || px>52) continue;
            const k=(Y+py)*W+X+px;
            if(!frame[k] || frame[k]===0x1710dcec)
                frame[k]=d<radius*.72 ? 0x3910dcec : 0x1710dcec;
        }
    }
    // Broken flares peel away at different speeds.
    for(let j=0;j<3;j++) {
        const v=(phase*2+j/3)%1, d=sin(PI*v);
        const a=.08+.66*v;
        tongue(a,a+.18*d,-8*d,-4*d,2.4*d,j===0?ice:'0ba9bf');
    }
    tongue(0,1,0,0,5,'106987');
    tongue(.1,.86,-4,-4,3,'0ba9bf');
    tongue(.16,.85+.11*sin(time),3+3*cos(time),4,2.6,'12c4ce');
    tongue(0,1,0,0,3.8,ice);
    tongue(.04,.65,-5,-2,2,'75fff0');
    tongue(0,.72+.09*sin(time),0,0,2.2,frost);
    tongue(.22,.53,4+2*sin(time),1,1.5,ice);
    for(let j=0;j<4;j++) {
        const u=(phase+j*.25)%1;
        const [x,y]=stream(.33+.83*u,(j%2?1:-1)*(4+u*6));
        line(j%2?ice:'8cfff1',x,y,x+2*(1-u),y);
    }
}
function portrait(head,angle,back,expression,phase,wind,life,top) {
    at(head,angle);
    const [fx,fy]=point(back?0:-6,2);
    soul([fx-X,fy-Y],phase,wind,life,back,top);
    at(head,angle);
    // Narrow jaw and exposed neck, dark undercut below the silver fringe.
    poly(ink,-7,-5,2,-9,8,-6,9,0,11,2,9,3,8,8,5,9,2,8,2,11,-6,10,-5,6,-9,7);
    poly(umber,-4,2,1,6,1,10,-5,9);
    poly(deep,-8,-4,5,-6,1,2,-2,4,-7,6,-6,3);
    line(teal,-7,5,-6,2,-8,0);
    if(!back) {
        poly(skin,-1,-4,7,-5,8,0,10,2,8,2,7,7,5,8,0,5);
        poly('fbb889',2,-4,7,-5,7,0,9,2,7,2,7,6,5,7,2,5);
        line(umber,6,4,8,4); line('ffdbac',6,6,7,6);
        line(red,5,1,2,4);
        poly(deep,-5,-5,3,-7,1,1,-1,-1,-2,3,-5,1);
        line(warm,-3,1,-2,0,-1,2); line(sun,-2,3,-2,5); line(light,-2,5);
        const [x,y]=point(6,0);
        at([x-X,y-Y]);
        line(ink,-3,expression==='focus'?-3:-2,0,-1,2,-1);
        if(expression==='shut') line(ink,-3,0,-1,1,1,0);
        else {
            line(teal,-2,0,1,0); line(ice,-1,0,1,0);
            line(frost,0,0); line(ink,1,1);
        }
        at(head,angle);
    } else {
        poly(indigo,-7,-4,7,-4,6,5,3,4,2,7,-4,6,-7,3);
        line(ice,-6,3,-4,5,-4,3,0,6);
    }
    // Individual locks have a dark broken edge on the underside.
    poly(ink,-6,0,-13,0,-10,-3,-15,-4,-10,-6,-13,-10,-5,-9,-7,-13,
        1,-11,5,-9,5,-12,8,-9,9,-7,12,-8,10,-5,12,-2,11,1,7,-4,5,-5,1,1,1,-3);
    poly('736d98',-6,-1,-11,-1,-8,-4,-13,-4,-8,-6,-11,-9,-4,-8,-6,-12,
        3,-9,6,-7,6,-10,8,-7,10,-6,10,-5,11,-2,7,-5,5,-6,2,-1,3,-5);
    poly(lilac,-10,-2,-6,-5,-12,-5,-7,-6,-10,-8,-2,-8,-5,-11,1,-9,5,-7,2,-5);
    poly(pearl,-10,-5,-4,-6,-8,-8,0,-7,-4,-11,2,-9,5,-7,-3,-4);
    line(white,-6,-8,-2,-8,2,-7); line(white,-3,-11,2,-9,4,-7);
    line(pearl,6,-10,7,-7,7,-6,9,-6,11,-3);
    line(white,4,-6,2,-3); line(pearl,-7,-2,-3,-3,1,-6);
    line('84fff0',-11,-2,-7,-2,-5,-3); line(ice,-12,-5,-10,-5);
}

// Two independent scarf ends. A less flexible, lined tailcoat follows the pelvis.
function scarf(p,wind,phase,lift,tuck) {
    at([0,0]);
    const speed=min(1,wind), time=phase*tau;
    for(const j of [1,0]) {
        const edge=(u,d)=>{
            const wave=sin(7*u-time+j)*4+sin(10*u-2*time)*1.7;
            const x=p[0]-u*(37+17*speed-17*tuck-j*7+3*sin(time+j));
            const y=p[1]+u*((16+13*j)*(1-speed)+1*speed-.51*lift)+
                wave*(.3+.8*u)+d*(4-u*1.4+sin(8*u-time)*.8);
            return [x,min(-2,y)];
        };
        for(const [w,color] of [[1.25,ink],[1,wine],[.72,j?shade:red]]) {
            const points=[];
            for(let i=0;i<=16;i++) points.push(edge(i/16,-w));
            points.push(edge(.83,0));
            for(let i=16;i>=0;i--) points.push(edge(i/16,w));
            poly(color,...points.flat());
        }
        for(let i=1;i<14;i++) line(j?red:silk,...edge((i-1)/16,-.7),...edge(i/16,-.7));
    }
}
function tails(hip,wind,wave,lift,tuck) {
    at(hip);
    const k=min(1,wind), y=min(-hip[1]-3,32-15*k-9*tuck-.6*lift+wave*2);
    const x=-21-k*16+tuck*8+wave*3;
    if(y<9) return;
    poly(ink,-7,-6,8,-5,10,y*.47,5,y-1,2,y-6,x+6,y+2,x,y-4,x-6,y, -13,6);
    poly('093851',-5,-4,6,0,9,y*.47,5,y-3,2,y-8,x+6,y,x,y-6);
    poly('12607a',-6,0,1,4,x+6,y-1,x,y-6);
    poly(deep,-8,-5,4,-3,0,9,x+4,y-8,x-4,y-2,-12,6);
    poly(indigo,-7,0,-3,1,-9,11,x-2,y-5,-12,9);
    line(brass,2,1,-3,11,x+4,y-8,x-4,y-2);
    if(y>22) line(sun,-5,12,-10,15);
}

function coat(p,angle,back,twist) {
    at(p,angle);
    poly(ink,-10,-22,-6,-28,8,-26,12,-21,8,-12,8,-5,11,6,4,1,-3,8,-13,12,-9,-4,-8,-12);
    poly(deep,-9,-22,-5,-27,7,-25,11,-21,7,-12,7,-4,9,4,4,0,-4,7,-11,10,-8,-4,-7,-13);
    poly(indigo,-7,-17,-2,-12,0,-7,-7,6,-10,8,-6,-4);
    line(brass,3,-7,2,-1,-3,5,-11,10);
    line(sun,2,-2,0,2);
    line(brass,6,-6,7,0,9,4);
    poly(leather,-8,-8,8,-8,8,-4,-8,-4);
    line(umber,-8,-8,8,-8); line(brass,2,-8,6,-8,6,-5,2,-5,2,-8);
    line(light,2,-8,4,-8);
    at(add(p,2*twist,0),angle+.08*twist);
    if(!back) {
        poly(night,-5,-23,9,-23,5,-9,2,-9);
        line(brass,-4,-24,-7,-18,-4,-18,-5,-16,2,-10,2,-9);
        line(sun,-7,-18,-4,-18,-5,-16,-1,-13);
        line(brass,10,-20,6,-11);
        for(const y of [-13,-10]) line(sun,-3,y,-2,y);
        poly(lilac,3,-23,7,-21,7,-16,5,-16,4,-14,0,-17);
        line(white,3,-21,1,-17); line(pearl,5,-19,5,-16);
    } else {
        line(brass,-9,-21,0,-14,8,-21);
        line(indigo,0,-14,0,-9);
    }
    poly(ink,-11,-23,-12,-30,0,-28,8,-26,10,-24,8,-20,4,-19,-6,-21);
    poly(wine,-10,-24,-11,-29,0,-27,8,-25,9,-23,6,-20,-4,-22);
    poly(red,-10,-28,0,-26,8,-24,6,-22,0,-23,-8,-26);
    line(silk,-10,-28,-6,-28,3,-25,7,-25);
    line('c52c43',-7,-24,1,-22,6,-21);
    if(!back) gem(5,-21);
}
function shoulder(p,far) {
    at(p);
    if(far) {
        poly(deep,-2,-4,3,-5,6,-2,6,4,0,3);
        line(brass,2,-5,5,-3,6,0);
        return;
    }
    poly(ink,-8,4,-8,-2,-5,-6,0,-7,4,-5,6,-1,4,4,-2,7,-4,3);
    poly('777492',-7,3,-7,-2,-4,-5,0,-6,4,-4,5,0,3,3,-2,5,-4,2);
    poly(lilac,-6,-1,-4,-5,0,-6,3,-4,4,-1,-1,-2);
    poly(pearl,-4,-2,-2,-5,0,-6,3,-3,-1,-3);
    line(white,-4,-5,0,-6,2,-5); line('86f9fa',-7,-1,-6,-3,-4,-5);
    line(silver,-5,1,-2,-1,1,0,3,2); line(mist,-3,1,-2,4,2,2);
    for(const h of [0,3]) {
        line(ink,-6,5+h,-2,7+h,3,5+h,6,1);
        line(brass,-6,4+h,-2,6+h,3,4+h,6,0);
        line(light,-4,5+h,-2,6+h,0,5+h);
    }
    line(sun,5,0,6,-1,7,0,6,2,5,0);
    line(light,6,0);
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
    poly(far?night:deep,1-r,0,r-2,0,r-1,3,r-2,d,-r+2,d,1-r,3);
    if(!armored) {
        poly(far?deep:indigo,0,2,r-1,3,r-2,d-4,0,d-6,-1,d*.5);
        line(ink,2-r,d*.6,r-2,d*.42);
        line(far?night:slate,2-r,d*.6+1,r-2,d*.42+1);
        line(far?slate:steel,r-1,4,r-2,d*.4);
        line(far?deep:slate,1-r,4,2-r,d*.55);
        return;
    }
    poly(far?night:deep,1-r,3,r-1,4,r-2,d-1,2-r,d-1);
    poly(far?deep:slate,0,3,r-1,4,r-2,d-4,0,d-3);
    line(far?slate:steel,1,5,1,d*.65);
    line(far?slate:blue,1-r,3,2-r,d-5);
    line(far?bronze:brass,1-r,d-4,0,d-5,r-2,d-4);
    if(!far) line(light,0,d-5,r-2,d-4);
}
function leg(hip,sole,far,angle,fold,rig,edit) {
    // The planted boot pivots on its toe or heel without piercing the floor.
    let ankle=add(sole,0,-max(4,3*cos(angle)+max(10*sin(angle),-4*sin(angle))+1));
    // Ease into full extension so one pixel of breath does not snap a knee.
    const span=hypot(ankle[0]-hip[0],ankle[1]-hip[1]);
    let knee=joint(hip,ankle,23,fold*mix(1,0.28,smooth(min(1,max(0,(span-41)/4)))));
    const [upper,lower,boot]=far?['farThigh','farKnee','farFoot']:['thigh','knee','foot'];
    const a=(edit[upper]||0)*rad, b=(edit[lower]||0)*rad;
    knee=turn(knee,hip,a);
    ankle=turn(turn(ankle,hip,a),knee,b);
    angle+=a+b+(edit[boot]||0)*rad;
    rig[upper]=[hip,knee];
    rig[lower]=[knee,ankle];
    rig[boot]=[ankle,turn(add(ankle,10,0),ankle,angle)];
    plate(hip,knee,5,far,false);
    plate(knee,ankle,4,far);
    at(knee);
    poly(ink,-5,-2,0,-3,5,-2,4,4,1,2,-4,4);
    poly(far?night:slate,-4,-1,0,-2,4,-1,3,2,1,1,-3,3);
    line(far?slate:blue,-4,-1,1,-2,4,-1);
    line(far?bronze:brass,-3,1,-1,0,1,0);
    if(!far) line(light,-1,0);
    at(ankle,angle);
    poly(ink,-4,-3,2,-5,4,-1,10,3,-4,3);
    poly(far?night:deep,-3,-3,2,-4,3,0,8,2,-3,2);
    line(far?steel:mist,-3,-2,1,-4,3,-1,8,2);
    line(far?slate:steel,-2,1,1,1,3,0); line(slate,-3,-1,-1,-2);
    line(far?deep:brass,-3,-3,1,-4,3,-1);
    line(far?steel:mist,4,1,6,0,8,2);
    line(umber,-3,2,2,2,4,1,8,2); line(brass,5,1,7,2);
}
function arm(base,hand,far,elbow) {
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
        line(sun,5,2*d,5,7*d,3,8*d); line(light,6,4*d,5,7*d);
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
    line(heat?rim:lilac,9,0,tip,0,l-4,0);
    line(teal,9,0,tip*.77,0); line(heat?rim:ice,9,0,tip*.59,0);
    line(frost,9,-1,tip*.42,-1);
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
    // Fine secondary edge with broken reflections inside the main arc.
    for(const i of [3,13,24]) {
        line(heavy?light:ice,...layer.slice(i,i+7).flatMap(v=>v[3]));
        line(heavy?fire:teal,...layer.slice(i+2,i+5).flatMap(v=>v[5]));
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
    if(perfect) {
        // Twelve marks spring open like the clock in the belfry.
        const radius=13+27*(1-(1-t)**3);
        for(let i=0;i<12;i++) {
            const a=tau*i/12, w=(1-t)*.23;
            const spoke=(r,offset=0)=>[r*cos(a+offset),r*sin(a+offset)];
            const edge=[];
            for(let j=-4;j<=4;j++) edge.push(...spoke(radius,w*j/4));
            line(i%3===0?light:'b247eada',...edge);
            const long=i%3===0;
            line(long?white:sun,...spoke(radius-(long?7:4)*(1-t)),...spoke(radius+2));
            if(long) poly(light,...spoke(radius+8*(1-t)),...spoke(radius+2,.045),
                ...spoke(radius-1),...spoke(radius+2,-.045));
        }
    }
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
function pose(clip,index,edit,layers,options) {
    const attacking=strikes.includes(clip);
    const custom=moves.includes(clip);
    const stance=stances.includes(clip)||custom;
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
        lean=-.018+c*.012; nod=-.045+sin(u*tau-.4)*.026; hip[1]+=breath;
        front=[-9,0]; rear=[9,0];
        nearHand=[-8+.85*c,-41+breath]; farHand=[14+.6*c,-44+breath];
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
        for(let j=0;j<3;j++) {
            const y=-15-j*17+4*sin(t*tau+j);
            const x=-44-30*s-6*j;
            poly('5424cced',x,y,-17,y-4,-3,y+1,-21,y+2);
            line('b986ffff',x,y,-34,y-1,-14,y);
        }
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
        const data=custom?weaponPose(clip,index):attacking?attackPose(clip,n):clip==='sheathe'?sheathePose(t):defensePose(clip,t);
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
    const rig={};
    const dx=edit.x||0, dy=edit.y||0, spin=(edit.torso||0)*rad;
    hip=add(hip,dx,dy);
    front=add(front,dx,dy); rear=add(rear,dx,dy);
    lean+=spin;
    const move=(a,h)=>add(hip,a*cos(lean)-h*sin(lean),a*sin(lean)+h*cos(lean));
    const head=move(0,-35), near=move(-7,-20), far=move(7,-20);
    const tilt=lean*.63+nod+(edit.head||0)*rad;
    rig.torso=[hip,head];
    rig.head=[head,turn(add(head,0,-13),head,tilt)];
    function bindArm(base,target,side,upper,lower) {
        const a=(edit[upper]||0)*rad, b=(edit[lower]||0)*rad;
        target=turn(add(target,dx,dy),hip,spin);
        const elbow=turn(joint(base,target,15,side),base,a);
        const hand=turn(turn(target,base,a),elbow,b);
        rig[upper]=[base,elbow];
        rig[lower]=[elbow,hand];
        return hand;
    }
    nearHand=bindArm(near,nearHand,bend,'arm','elbow');
    farHand=bindArm(far,farHand,reach,'farArm','farElbow');
    const wrist=spin+((edit.arm||0)+(edit.elbow||0)+(edit.wrist||0))*rad;
    if(blade!==undefined) blade+=wrist;
    if(hammer!==undefined) hammer+=wrist;
    const weaponAngle=blade??hammer??wrist;
    rig.wrist=[nearHand,turn(add(nearHand,18,0),nearHand,weaponAngle)];
    // The rising trail passes behind the head. Its return crosses the boots.
    if (!options.hideFX) {
        if (clip==='bell') chime(n);
        else if (attacking) trail(clip,n);
    }
    const grip=['climb','wall','traverse','lever','swing'].includes(clip);
    const duet=ballroomClips.includes(clip) || clip==='dance' || clip==='bow';
    const curled=['vault','mantle','pickup','death'].includes(clip);
    const tuck=grip||back ? 1 : duet ? .75 : curled ? min(1,max(0,lean*1.3)) : 0;
    if(!options.freeHand && !grip && !duet && !back && tuck<.95) {
        // Keep the empty scabbard on the harness during cuts. Tilt it clear
        // of the floor as the hips drop, and tuck it in during a roll.
        const {grip:socket,angle}=backSwordPose(hip,lean);
        const slope=max(angle,PI-Math.asin(min(1,max(0,(-socket[1]-6)/59))));
        const end=min(59,(socket[0]+85)/max(.1,-cos(slope)))*(1-tuck*.78);
        at(hip,lean);
        poly(ink,-24,-27,-19,-29,-5,-19,-7,-14);
        line(umber,-22,-26,-7,-17);
        at(socket,slope);
        poly(ink,2,-4,end-6,-3,end,0,end-6,3,2,4);
        poly(deep,3,-3,end-6,-2,end-2,0,end-6,2,3,3);
        line(steel,3,-3,end-6,-2,end-2,0);
        line(brass,6,-3,6,3); line(brass,end-8,-2,end-8,2);
        line(sun,end-6,-2,end-2,0,end-6,2);
        line(teal,11,-1,end-10,-1);
    }
    if(!options.freeHand && (mounted || (blade===undefined && !back && !grip && !duet))) {
        // Seat the grip behind the shoulder.
        const {grip:handle,angle}=backSwordPose(hip,lean);
        // Belt the grip flat against the upper back on a vault. Keep
        // the authored handoff point when the knight draws or sheathes.
        const tension=mounted ? 0 : tuck;
        at(lerp(handle,move(-12,-20),tension),angle+.48*tension);
        poly(ink,-16,-2,4,-2,4,2,-16,2);
        line(umber,-15,0,3,0);
        for(let i=-12;i<=0;i+=4) line(bronze,i-1,1,i,-1);
        line(sun,-16,-1,-16,1); line(light,-16,-1);
        poly(ink,2,-5,5,-6,6,6,2,5);
        line(sun,3,-4,4,4); line(mist,3,-4,4,-5); gem(4,0);
    }
    const flow=clip==='brake'?index-index%4:index;
    // No discontinuity in the cloth at the jump apex or in chained cuts.
    const cycle=attacking||stance||['jump','fall','double_jump'].includes(clip)?t:flow/FRAMES;
    tails(hip,wind,wave,lift,tuck);
    scarf(move(-5,-26),wind,cycle,lift,tuck);
    leg(move(4,0),rear,true,ra,rearFold,rig,edit);
    leg(move(-4,0),front,false,fa,frontFold,rig,edit);
    arm(far,farHand,true,rig.farElbow[0]); glove(farHand,true);
    if (ballroomClips.includes(clip)) {
        // Open gauntlet, with the fingertips catching the light at the clasp.
        at(farHand,clip==='twirl'?-0.7:-0.23);
        line(ink,1,2,5,0,5,-1,1,-1);
        line(mist,-1,0,3,0,4,-1); line(light,0,1,3,1);
    }
    coat(hip,lean,back,twist);
    const closed=faint || (clip==='hurt' && index<9) || (clip==='bow' && s>.8)
        || (clip==='idle' && index===18);
    const replaces=slot=>layers.some(l=>l.replace && l.slot===slot);
    if(!replaces('head')) portrait(head,tilt,back,closed?'shut':attacking||stance?'focus':'rest',
        cycle,wind,clip==='death'?1-smooth(min(1,t*1.22)):1,attacking||stance?-142:-102);
    if(!mounted && blade!==undefined && !replaces('wrist')) {
        const heat=clip==='charged'?3:clip.startsWith('charge')?floor(t*3):0;
        const flash=attacking?max(0,1-Math.abs(n-6)/1.6):0;
        if(!options.freeHand) sword(nearHand,blade,mix(20,length,smooth(bladeReveal)),heat,flash,
            ['charged','chain_5','finisher'].includes(clip));
        glove(farHand,true);
    }
    if(clip==='block'||clip==='parry') impact(clip,t);
    if(hammer!==undefined && !replaces('wrist')) mallet(nearHand,hammer);
    arm(near,nearHand,false,rig.elbow[0]); glove(nearHand,false);
    if (['climb','wall','traverse','lever'].includes(clip)) {
        // Keep the leading forearm readable against the hair and scarf.
        plate(rig.farElbow[0],farHand,4,true);
        glove(farHand,false);
        at(farHand);
        line(sun,-2,-2,1,-2); line(light,0,-2,1,-2);
    }
    if (clip==='hammer' && (index===11 || index===12)) glint(31,-36,3);
    const sockets={root:[[0,0],0],hand:[nearHand,wrist],farHand:[farHand,spin+((edit.farArm||0)+(edit.farElbow||0))*rad]};
    for(const [name,[p,q]] of Object.entries(rig)) {
        const axis=name==='torso'||name==='head'?-PI/2:['wrist','foot','farFoot'].includes(name)?0:PI/2;
        sockets[name]=[p,Math.atan2(q[1]-p[1],q[0]-p[0])-axis];
    }
    // 以鞋底为原点，导出经过骨骼编辑的真实握点、手腕朝向和透视长度。
    const weapon=[...nearHand.map(round),round((blade??wrist)*10000)/10000,round(length??0)];
    if(custom) weapon.push(...farHand.map(round));
    return {rig,sockets,weapon};
}


export const sheets=[
    {name:'knight',rows:clips,w:144,h:112,fx:90,fy:104,count:FRAMES},
    {name:'knight_strikes',rows:strikes,w:W,h:H,fx:X,fy:Y,count:strikeFrames,vertical:true},
    {name:'knight_stances',rows:stances,w:W,h:H,fx:X,fy:Y,count:strikeFrames,vertical:true}
];
export const arsenal={name:'knight_arsenal',rows:moves,w:W,h:H,fx:X,fy:Y,count:strikeFrames,vertical:true};
export function layout(clip) { return moves.includes(clip)?arsenal:sheets.find(s=>s.rows.includes(clip)); }

function composite(x,y,data,k) {
    x+=X; y+=Y;
    if(x<0||x>=W||y<0||y>=H){overflow=true;return;}
    const i=y*W+x, old=frame[i], a=data[k+3]/255, b=(1-a)*(old?((old>>>24)||255)/255:0);
    const channel=(j,shift)=>round((data[k+j]*a+((old>>>shift)&255)*b)/(a+b));
    frame[i]=(round(255*(a+b))<<24)|(channel(0,16)<<16)|(channel(1,8)<<8)|channel(2,0);
}

// Return a tightly cropped RGBA cell for both Canvas and the PNG encoder.
export function render(clip,n,project={},freeHand=false) {
    const {w,h,fx,fy,count}=layout(clip);
    const options=project.clips?.[clip]||{};
    const layers=(project.layers||[]).filter(l=>!l.hidden && (!l.clip||l.clip===clip)
        && (l.frame==null||l.frame===floor(n)));
    const edit=sampleKeys(options,n,count);
    overflow=false;
    frame.fill(0);
    const {rig,sockets,weapon}=pose(clip,n,edit,layers,freeHand?{...options,freeHand}:options);
    for(const layer of layers) {
        if(layer.replace && layer.slot==='root') {frame.fill(0);overflow=false;}
        stamp(layer,sockets[layer.slot],composite);
    }
    const pixels=new Uint8ClampedArray(w*h*4);
    for(let i=0;i<frame.length;i++) {
        const color=frame[i];
        if(!color) continue;
        const x=i%W-X+fx, y=floor(i/W)-Y+fy;
        if(x<0||x>=w||y<0||y>=h){overflow=true; continue;}
        const k=4*(y*w+x);
        pixels[k]=(color>>>16)&255; pixels[k+1]=(color>>>8)&255; pixels[k+2]=color&255;
        pixels[k+3]=(color>>>24)||255;
    }
    // Final pixel touch-ups stay in cell space, independent of the rig.
    for(const [i,color] of Object.entries(options.paint?.[floor(n)]||{})) {
        const k=4*i;
        if(color<0) pixels.fill(0,k,k+4);
        else pixels.set([color>>>16,(color>>>8)&255,color&255,255],k);
    }
    return {pixels,rig,sockets,weapon,edit,overflow,w,h,fx,fy};
}
