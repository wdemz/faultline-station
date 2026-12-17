// Keys in sole-relative pixels. n=6 is the simulation's contact frame.
// The five basic attacks recover to the same stance. In the uninterrupted
// combination each move instead inherits the preceding cut's exact exit.
export const strikes = ['attack','air_attack','bell','rising_cut','thrust','ready_slash',
    'cleave','finisher','chain_1','chain_2','chain_3','chain_4','chain_5','charged','draw_chain'];
export const strikeFrames=27;
// Keep the hit locked to 15. Ease the last three samples into the handoff,
// including on the short links that skip one of those samples at 60 Hz.
export const strikeKey=i=>i<15 ? i*6/15 : sample([6,6.47,7,7.55,8.15,8.8,9.45,10,10.48,10.82,10.96,11],i-15);

const {sin,cos,hypot,max,min,PI} = Math;

// Original projections remain the endpoint of the contact flash. The
// physical greatsword is shorter and narrower, including in foreshortening.
export function bladeProfile(reach) {
    const length=reach*.86;
    const r=min(5.5,max(3,.09*length));
    return {length,r,tip:length-min(12,length*.22)};
}

export function backSwordPose([x,y],lean) {
    return {
        grip:[x-22*cos(lean)+26*sin(lean),y-22*sin(lean)-26*cos(lean)],
        angle:1.94+lean,
        length:72,
    };
}

function backSwordKey([x,y,lean,left,right,...feet],turns=0) {
    const {grip,angle,length}=backSwordPose([x,y],lean);
    return [x,y,lean,left,right,...grip,angle+turns*2*PI,length,...feet];
}

// Shape-preserving cubic interpolation. Zero velocity at a reversal keeps
// the planted foot flat and the sword from swinging past its authored arc.
export function sample(keys,t) {
    const i=Math.max(0,Math.min(keys.length-2,Math.floor(t)));
    const a=keys[i], b=keys[i+1];
    const u=Math.min(1,Math.max(0,t-i));
    const slope=(p,q)=>p*q<=0?0:2*p*q/(p+q);
    const channel=(v,w,before,after)=>{
        const d=w-v;
        return v+d*u*u*(3-2*u)+u*(1-u)*((1-u)*slope(v-before,d)-u*slope(d,after-w));
    };
    const before=keys[i-1]??a, after=keys[i+2]??b;
    return Array.isArray(a) ? a.map((v,j)=>channel(v,b[j],before[j],after[j])) :
        channel(a,b,before,after);
}


// [hip x, hip y, trunk tilt, trailing foot x, leading foot x,
//  forward grip x, grip y, blade angle, projected blade length,
//  optional clearance of the trailing and leading boots].
// Angles are unwrapped across the back and over the crown. Short blade
// projections occur as the sword turns toward or away from the camera.
const idle = [0,-49,.03,-9,9, -8,-42,-4.09,78];
const grab = [-1,-48,0,-9,9, -22,-56,-4.12,78];
const draw = backSwordKey([-2,-46,-.08,-9,9],-1);
const ready = [0,-49,.03,-9,9, 9,-45,.49,81];

const slash = [
    idle, grab, draw,
    [-5,-44,-.16,-9,11, -22,-70,-3.58,81,0,2],
    [-4,-42,-.1,-9,18, -11,-77,-2.75,76,0,4],
    [2,-40,.24,-9,26, 17,-76,-1.44,61,0,2],
    [9,-38,.60,-9,29, 36,-39,.04,83],
    [11,-36,.66,-9,29, 35,-34,.29,84],
    [9,-37,.57,-9,29, 30,-32,.355,80],
    [6,-42,.37,-9,25, 21,-35,.395,79,0,2],
    [3,-47,.18,-9,15, 14,-41,.46,79,0,2],
    ready,
];
const readySlash = [
    ready,
    [-1,-48,.03,-9,9, 15,-54,-.4,79],
    [-2,-46,-.07,-9,9, 9,-75,-1.82,63],
    [-5,-44,-.16,-9,11, -12,-78,-2.56,73,0,2],
    ...slash.slice(4),
];
const rising = [
    ready,
    [-1,-47,.09,-9,11, 7,-41,.95,48,0,1],
    [-3,-44,.21,-9,16, 2,-37,1.73,36,0,3],
    [-4,-40,.32,-9,22, -6,-35,2.45,51,0,2],
    [-5,-37,.47,-9,25, -13,-33,2.94,78],
    [-1,-34,.68,-9,25, 12,-27,1.32,26],
    [6,-37,.48,-9,25, 32,-40,-.14,83],
    [9,-41,.12,-9,25, 31,-59,-.76,83],
    [7,-45,-.1,-9,25, 18,-70,-1.30,71],
    [4,-46,-.14,-9,20, 15,-65,-.85,75,0,3],
    [1,-48,-.02,-9,12, 14,-54,-.15,79,0,2],
    ready,
];
const thrust = [
    ready,
    [-2,-47,.04,-9,9, 7,-46,.27,82],
    [-5,-44,.1,-9,9, 0,-47,.09,83],
    [-9,-41,.14,-9,12, -9,-48,.03,84,0,2],
    [-11,-39,.18,-9,20, -15,-48,.02,84,0,5],
    [-2,-36,.5,-9,32, 6,-46,.02,84,0,3],
    [17,-31,1.00,-9,41, 54,-44,.02,84],
    [18,-30,1.02,-9,41, 55,-44,.02,84],
    [16,-31,.96,-9,41, 51,-43,.03,84],
    [9,-37,.66,-9,31, 35,-40,.10,83,0,4],
    [3,-45,.26,-9,16, 17,-42,.32,82,0,4],
    ready,
];
// A backswing along the outside of the leading knee. The edge skims
// across the shins during contact, then lifts into the next guard.
const cleave = [
    ready,
    [-1,-46,.1,-10,9, 13,-48,-.09,82,1,0],
    [-3,-42,.19,-16,9, 10,-53,-1.34,48,2,0],
    [-6,-39,.29,-20,9, -7,-51,-2.65,61],
    [-8,-36,.46,-20,14, -18,-45,-3.27,82,0,3],
    [-3,-30,.78,-20,22, -5,-32,-2.83,54,0,3],
    [8,-28,.94,-20,28, 37,-25,.17,84],
    [10,-28,.96,-20,28, 36,-24,.24,82],
    [8,-30,.87,-20,28, 28,-26,.29,78],
    [3,-38,.52,-15,28, 19,-33,.36,80,3,0],
    [0,-45,.23,-9,17, 13,-41,.45,81,0,4],
    ready,
];
const finisher = [
    ready,
    [-1,-48,.05,-12,9, 16,-56,-.44,80,2,0],
    [-2,-47,-.08,-16,9, 15,-76,-1.42,62],
    [-4,-46,-.15,-16,11, 1,-83,-2.21,68,0,3],
    [-6,-44,-.22,-16,17, -10,-82,-2.84,81,0,7],
    [-1,-42,.06,-16,24, 13,-81,-1.97,63,0,4],
    [12,-34,.83,-16,31, 43,-35,.24,84],
    [14,-30,.99,-16,31, 42,-28,.32,84],
    [12,-31,.94,-16,31, 39,-28,.32,84],
    [6,-37,.66,-13,31, 28,-32,.36,82,2,0],
    [1,-45,.27,-9,18, 15,-40,.43,81,0,4],
    ready,
];

const air = [
    [-2,-43,.25,-17,14, -16,-52,-3.87,78,10,17],
    [-3,-43,.16,-17,14, -18,-62,-3.96,78,11,17],
    backSwordKey([-4,-43,.05,-18,14,12,16],-1),
    [-5,-45,-.05,-18,14, -19,-76,-3.25,81,14,16],
    [-4,-46,-.1,-19,14, -8,-83,-2.58,77,15,15],
    [1,-44,.31,-22,15, 17,-76,-1.26,66,17,12],
    [7,-39,.86,-26,14, 39,-37,.37,83,20,9],
    [8,-37,.96,-26,13, 34,-32,.75,45,21,8],
    [6,-38,.86,-24,13, 19,-34,1.79,35,19,9],
    [2,-40,.64,-21,12, -3,-47,2.57,75,16,11],
    backSwordKey([-1,-42,.40,-18,13,13,14]),
    [-2,-43,.25,-17,14, -16,-52,2.41,78,10,17],
];
const bell = [
    idle, grab, draw,
    [-4,-41,.25,-9,12, -16,-52,-3.69,76,0,3],
    [-6,-35,.49,-9,19, -13,-35,-3.45,78,0,6],
    [0,-34,.52,-9,24, 14,-32,-5.34,37],
    [7,-44,.09,-9,24, 25,-53,-7.07,55],
    [10,-47,-.08,-9,24, 24,-65,-7.49,64,3,0],
    [9,-46,-.12,-6,24, 19,-70,-7.63,70,4,0],
    [5,-43,.02,-9,21, 16,-61,-7.17,78,0,2],
    [1,-47,.03,-9,13, 14,-49,-6.35,81,0,3],
    [...ready.slice(0,7),.49-2*Math.PI,81],
];

// The figure-eight starts at waist height, recoils toward the far shoulder
// and reverses. Preserve momentum between clips by carrying the spread
// stance (and the same two hand anchors) across every cut.
const cross = [4,-40,.34,-11,27, 22,-42,.46,77];
const reverse = [-3,-40,.2,-19,19, 11,-62,-1.12,67];
const lunge = [10,-34,.73,-17,33, 21,-31,.55,55];
const overhead = [0,-44,-.12,-12,25, 2,-86,-2.51,79];
const chain1 = [
    ready,
    [-1,-47,.08,-10,9, 6,-43,.93,49,1,0],
    [-3,-45,.09,-11,10, -2,-46,1.86,45],
    [-6,-43,.11,-11,14, -12,-50,2.81,76,0,2],
    [-7,-42,.15,-11,20, -21,-52,3.39,81,0,4],
    [0,-42,.29,-11,25, -1,-53,4.43,44,0,2],
    [7,-40,.46,-11,27, 33,-48,6.28,84],
    [10,-38,.52,-11,27, 34,-42,6.54,81],
    [9,-38,.52,-11,27, 31,-39,6.73,77],
    [7,-39,.47,-11,27, 27,-39,6.82,72],
    [5,-40,.38,-11,27, 24,-41,6.78,75],
    [...cross.slice(0,7),.46+2*Math.PI,77],
];
// Enter the same cut from idle without popping the blade off its mount.
const drawChain = [
    ...[idle,grab,draw].map(key=>[...key.slice(0,7),key[7]+2*PI,key[8]]),
    [-6,-43,.11,-11,14, -23,-60,2.81,77,0,2],
    ...chain1.slice(4),
];
const chain2 = [
    cross,
    [1,-39,.33,-13,27, 14,-39,.66,61,2,0],
    [-3,-37,.41,-17,27, 3,-37,1.29,37,2,0],
    [-6,-34,.51,-19,27, -8,-38,2.35,52],
    [-7,-32,.58,-19,27, -15,-40,2.98,80],
    [-1,-30,.72,-19,27, 10,-32,1.85,32],
    [7,-33,.68,-19,27, 35,-33,.06,84],
    [9,-34,.6,-19,27, 36,-36,-.14,83],
    [7,-36,.49,-19,27, 31,-42,-.4,81],
    [3,-38,.34,-19,24, 24,-50,-.68,77,0,2],
    [-1,-39,.24,-19,21, 16,-58,-.93,72,0,2],
    reverse,
];
// Pivot past a brief back view. Only the stepping foot clears the ground.
// The other boot stays planted through the change of direction.
const chain3 = [
    reverse,
    [-5,-41,.13,-19,18, 6,-55,-1.86,61,0,2],
    [-7,-42,.04,-19,10, -8,-50,-2.53,73,0,4],
    [-8,-42,-.03,-19,8, -20,-49,-3.05,82],
    [-8,-41,.09,-17,8, -23,-50,-3.3,80,2,0],
    [0,-38,.43,-17,21, -2,-44,-2.24,40,0,4],
    [11,-35,.66,-17,33, 39,-42,.06,84],
    [14,-32,.86,-17,33, 41,-35,.29,83],
    [14,-31,.91,-17,33, 37,-30,.38,76],
    [13,-32,.86,-17,33, 31,-29,.42,68],
    [11,-33,.79,-17,33, 25,-30,.49,60],
    lunge,
];
// Wind the blade under the lead knee to lift it over the head, suspending
// the pose for a short beat before the jump.
const chain4 = [
    lunge,
    [6,-32,.72,-17,33, 14,-29,1.10,31],
    [1,-30,.77,-17,33, 4,-28,1.92,29],
    [-4,-29,.8,-17,30, -5,-28,2.57,48,0,2],
    [-4,-30,.7,-17,25, -11,-31,2.93,78],
    [0,-32,.64,-17,25, 14,-27,1.39,26],
    [6,-37,.4,-17,25, 33,-42,-.23,84],
    [7,-43,.01,-17,25, 28,-65,-1.03,83],
    [4,-44,-.14,-15,25, 14,-82,-1.86,61,3,0],
    [1,-44,-.15,-12,25, 4,-86,-2.41,79],
    overhead, overhead,
];
const chain5 = [
    overhead,
    [-1,-39,-.09,-12,23, 1,-79,-2.58,82,0,3],
    [0,-46,-.08,-12,18, 0,-89,-2.69,83,0,15],
    [3,-60,-.07,-13,18, -1,-103,-2.83,84,16,36],
    [5,-68,-.01,-16,19, 4,-111,-2.76,84,29,46],
    [8,-58,.39,-16,24, 24,-90,-1.86,57,20,26],
    [12,-35,.85,-16,33, 43,-33,.30,84],
    [14,-28,1.05,-16,33, 43,-26,.30,84],
    [14,-28,1.05,-16,33, 43,-26,.30,84],
    [11,-32,.9,-16,33, 38,-28,.32,84],
    [5,-40,.51,-10,26, 23,-35,.38,83,2,0],
    ready,
];

// Chamber progressively lower as the three charge thresholds pass.
// Keep the release pose identical even when the player holds at maximum.
const coiled = [-8,-36,.05,-21,21, -13,-82,-3.33,84];
const charge = [
    idle, grab, draw,
    [-4,-45,-.13,-15,9, -20,-79,-3.73,81,2,0],
    [-6,-43,-.16,-21,9, -17,-84,-3.39,83],
    [-6,-42,-.12,-21,15, -16,-83,-3.36,83,0,3],
    [-7,-41,-.09,-21,21, -15,-82,-3.24,84],
    [-7,-40,-.08,-21,21, -15,-83,-3.21,84],
    [-7,-39,-.03,-21,21, -14,-82,-3.28,84],
    [-8,-38,.01,-21,21, -14,-81,-3.34,84],
    [-8,-37,.03,-21,21, -14,-82,-3.32,84],
    coiled,
];
const chargeReady = [
    ready, readySlash[1], readySlash[2],
    [-4,-45,-.13,-15,9, -7,-82,-2.52,80,2,0],
    ...charge.slice(4),
];
const charged = [
    coiled,
    [-9,-36,-.01,-21,21, -15,-82,-3.30,84],
    [-9,-38,-.11,-21,21, -17,-84,-3.22,84],
    [-7,-41,-.20,-21,24, -15,-86,-2.95,84,0,3],
    [-4,-43,-.21,-21,29, -8,-86,-2.64,84,0,5],
    [3,-42,.09,-21,35, 14,-82,-1.90,63,0,3],
    [15,-31,.96,-21,38, 48,-32,.28,85],
    [17,-26,1.10,-21,38, 46,-24,.27,85],
    [16,-26,1.08,-21,38, 45,-24,.27,85],
    [12,-30,.94,-18,38, 39,-27,.31,85,2,0],
    [5,-39,.49,-9,27, 24,-35,.38,83,0,3],
    ready,
];

// The guard receives the hit near the forte, then yields at the hips.
// An on-time deflection instead opens the blade outward before settling.
const braced = [-2,-41,.26,-14,18, 20,-44,-1.28,82];
const guard = [
    idle, grab, draw,
    [-2,-45,-.04,-12,9, -16,-73,-3.19,81,2,0],
    [-3,-43,.06,-14,9, 5,-78,-2.07,68],
    [-3,-42,.18,-14,14, 18,-62,-1.18,78,0,2],
    braced,
];
const guardReady = [
    ready,
    [-1,-47,.08,-11,9, 14,-45,-.12,82,2,0],
    [-2,-45,.15,-14,9, 18,-46,-.76,82],
    [-2,-42,.24,-14,14, 20,-45,-1.16,82,0,2],
    braced,
];
const block = [
    braced,
    [-7,-38,.1,-14,18, 11,-43,-1.47,82],
    [-10,-36,.01,-14,18, 7,-42,-1.55,82],
    [-8,-37,.07,-14,18, 10,-42,-1.52,82],
    [-5,-39,.19,-14,18, 16,-43,-1.36,82],
    braced,
];
const parry = [
    braced,
    [-4,-39,.18,-14,18, 16,-43,-1.42,82],
    [2,-40,.29,-14,18, 26,-51,-1.04,83],
    [6,-41,.31,-14,18, 31,-57,-.61,84],
    [6,-41,.3,-14,18, 31,-58,-.55,84],
    [3,-41,.28,-14,18, 28,-54,-.85,83],
    [0,-41,.26,-14,18, 24,-48,-1.16,82],
    braced,
];
const sheathe = [
    ready,
    [1,-47,.09,-9,9, 13,-49,.02,82],
    [2,-45,.15,-9,9, 17,-62,-.86,80],
    [1,-46,.08,-9,9, 14,-78,-1.51,64],
    [-1,-48,.03,-9,9, 1,-86,-2.17,67],
    [-2,-48,-.03,-9,9, -14,-81,-2.85,80],
    [-1,-48,.02,-9,9, -19,-76,-3.64,78],
    backSwordKey([0,-49,.03,-9,9],-1),
    [0,-49,.04,-9,9, -21,-58,-4.08,78],
    idle,
];

const tracks = {attack:slash, air_attack:air, bell, rising_cut:rising, thrust,
    ready_slash:readySlash, cleave, finisher, chain_1:chain1, chain_2:chain2,
    chain_3:chain3, draw_chain:drawChain, chain_4:chain4, chain_5:chain5, charged, charge,
    charge_ready:chargeReady, guard, guard_ready:guardReady, block, parry, sheathe};
for (const keys of Object.values(tracks)) {
    for (const key of keys) while (key.length<11) key.push(0);
}

const onBack = ['attack','bell','air_attack','charge','guard','draw_chain'];
function solve(clip,n) {
    const keys=tracks[clip], t=n/(keys.length-1);
    let [x,y,lean,left,right,hx,hy,angle,projection,leftUp,rightUp]=sample(keys,n);
    const air=clip==='air_attack', drawn=onBack.includes(clip), returning=clip==='sheathe';
    // The pelvis reverses before the shoulders. The heel peels up on the
    // drive, then the trailing boot catches up after contact. The chain's
    // endpoints remain authored pairs rather than resetting between hits.
    let heel=0, twist=0, roll=0;
    if (strikes.includes(clip)) {
        const load=sample([0,0,0,.54,1,.24,0],n);
        const drive=sample([0,0,0,0,.08,.84,1,.87,.43,.1,0,0],n);
        const trail=sample([0,0,0,0,0,0,0,.55,1,.63,0,0],n);
        const jump=clip==='chain_5', upward=['rising_cut','chain_4','bell'].includes(clip);
        const heavy=jump || clip==='charged' || clip==='finisher';
        twist=sample([0,0,0,-.6,-1,-.55,.62,1,.88,.4,0,0],n);
        x+=(jump?0:-3*load)+(heavy?4:3)*drive;
        y+=(jump?0:3*load)+(upward?-1:2)*drive;
        lean+=.085*twist;
        if (air) {
            leftUp+=6*drive;
            rightUp+=8*load;
            right+=6*drive;
        } else {
            heel=.48*drive+.16*trail;
            roll=-.32*Math.min(1,rightUp/4)*(jump?0:1);
            leftUp+=3*trail;
            left+=6*trail+10*(1-cos(heel))+3*sin(heel);
        }
    }
    const drawTime=returning ? 9-n : air ? min(n,12-n) : n;
    const mounted=(drawn||returning) && drawTime<=2;
    const bladeReveal=drawn||returning ? min(1,max(0,(drawTime-2)/1.3)) : 1;
    const airborne=clip==='chain_5' ? sample([0,0,.36,1,1,.85,0],n) : 0;

    // Couple both wrists to the grip. While drawing from the back, the
    // lower hand leaves its resting position to catch the moving pommel.
    const grasp=(drawn||returning) ? sample([0,0,0,.65,1],drawTime) : 1;
    const free=air?[22,-65]:[13,-46];
    // At shallow grazing angles it is the wide bevel, not the point,
    // that reaches the floor first. Ease the tip up before solving the
    // supporting hand so both wrists follow the same rigid handle.
    const tilt=Math.atan2(sin(angle),cos(angle));
    const grazing=min(1,max(0,2*(1-tilt)));
    const ceiling=Math.asin(min(1,(-hy-9)/(projection-12)));
    const blade=angle-grazing*max(0,tilt-ceiling);
    const nearHand=[hx,hy];
    const farHand=[hx-11*cos(blade),hy-11*sin(blade)].map((p,i)=>free[i]+grasp*(p-free[i]));

    // Both arms are two 15-pixel links. Shift the grip as one piece at
    // full extension so the blade stays rigid under the second hand.
    for (const side of [-1,1,-1]) {
        const hand=side<0?nearHand:farHand;
        const dx=hand[0]-(x+side*7*cos(lean)+20*sin(lean));
        const dy=hand[1]-(y+side*7*sin(lean)-20*cos(lean));
        const excess=1-29.75/hypot(dx,dy);
        if (excess>0) for (const wrist of [nearHand,farHand]) {
            wrist[0]-=dx*excess;
            wrist[1]-=dy*excess;
        }
    }
    const slope=Math.abs(sin(blade));
    const limit=sin(blade)>0?-nearHand[1]-1:nearHand[1]+141;
    const margin=max(0,8*Math.abs(cos(blade))-12*slope);
    const length=min(projection,(limit-margin)/max(.001,slope));

    // Let the near elbow lead a draw behind the shoulder. The off arm
    // folds in depth when its wrist passes close to the shoulder line.
    const u=nearHand[0]-x+7*cos(lean)-20*sin(lean);
    const v=nearHand[1]-y+7*sin(lean)+20*cos(lean);
    const bend=-.91*min(1,max(-1,(v+.55*u+4)/11));
    const distance=hypot(farHand[0]-x-7*cos(lean)-20*sin(lean),
        farHand[1]-y-7*sin(lean)+20*cos(lean));
    const reach=-.86*min(1,distance/16);
    const effort=strikes.includes(clip) ? sample([0,.08,.22,.34,.47,.82,1,1,.85,.58,.23,0],n) : 0;
    const charging=clip==='charge' || clip==='charge_ready';
    const wind=air ? .85+.24*effort : charging ? .06+.57*t :
        clip==='charged' ? .06+.57*(1-t)+.81*effort :
        .06+.57*max(0,lean-.03)+.51*effort+.46*airborne;
    const nod=-.37*lean+.08*(1-effort)-.23*airborne-(clip==='bell' ? .31*sin(PI*t) : 0);
    return {
        hip:[x,y], lean, nod, front:[left,-leftUp], rear:[right,-rightUp],
        fa:air ? .78-.41*twist : .54*airborne+.48*max(0,lean-.08)+heel,
        ra:air ? -.24+.37*twist : -.24*airborne+roll,
        twist,
        nearHand,farHand,blade,length,wind,lift:air?10*effort:6*effort+7*airborne,
        mounted,bladeReveal,bend,reach,
        back:clip==='chain_3' && n>=2 && n<4.8,
    };
}

export function attackPose(clip,n) {
    return solve(clip==='draw_chain' && n>=4?'chain_1':clip,n);
}
export function defensePose(clip,t) {
    return solve(clip,t*(tracks[clip].length-1));
}
export function sheathePose(t) {
    return defensePose('sheathe',t);
}
