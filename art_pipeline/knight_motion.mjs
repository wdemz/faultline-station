// Sole-relative motion keys. Each track runs on the existing 24-cell row.
import {sample} from './knight_attacks.mjs';
const {sin, cos, PI, min, max} = Math;
const idle=[0,-49,.037,.058, -9,0,0, 9,0,0, -7,-42,14,-46];
const keys={
    // hip, pitch, head, trailing boot (x,y,angle), leading boot, wrists.
    // The hit is already visible on the first sample, even on a short cue.
    hurt:[
        [-6,-41,-.56,-.24, -10,0,0, 13,-9,-.38, -29,-56,13,-65],
        [-10,-38,-.73,-.29, -14,0,.13, 16,-16,-.49, -38,-63,8,-71],
        [-9,-36,-.48,-.16, -15,0,0, 14,-11,-.28, -31,-47,12,-61],
        [-8,-38,-.54,-.18, -15,0,0, 12,-9,-.25, -34,-50,10,-57],
        [-8,-37,-.45,-.12, -15,0,0, 10,-6,-.16, -30,-47,12,-53],
        [-5,-36,.05,.19, -15,0,0, 9,0,0, -19,-36,20,-43],
        [-2,-44,.15,.09, -12,-2,.25, 9,0,0, -11,-38,18,-42],
        idle
    ],
    interact:[
        idle,
        [-3,-46,-.06,.02, -9,0,0, 11,-3,-.14, -9,-52,16,-54],
        [-7,-41,-.15,.05, -9,0,0, 17,-6,-.22, -6,-59,17,-60],
        [1,-39,.21,-.07, -9,0,.38, 23,0,0, 13,-56,28,-61],
        [8,-37,.52,-.19, -8,0,.63, 23,0,0, 31,-53,35,-57],
        [6,-38,.36,-.11, -6,-2,.34, 23,0,0, 29,-53,33,-57],
        [-2,-40,-.06,.05, -9,0,0, 21,-2,.04, 11,-50,16,-54],
        [0,-46,.04,.05, -9,0,0, 13,-4,.21, -3,-46,14,-49],
        idle
    ],
    hammer:[
        idle,
        [-2,-45,-.07,.01, -9,0,0, 10,-2,-.1, -18,-57,13,-52],
        [-7,-41,-.22,-.09, -9,0,0, 15,-6,-.23, -26,-74,12,-59],
        [-3,-39,.04,-.11, -9,0,.26, 22,-3,-.12, -9,-80,22,-58],
        [8,-35,.64,-.16, -8,0,.61, 25,0,0, 15,-36,27,-41],
        [10,-33,.74,-.19, -5,-3,.54, 25,0,0, 19,-29,27,-39],
        [6,-39,.39,-.08, -9,0,.15, 25,0,0, 9,-46,23,-48],
        [1,-45,.13,.01, -9,0,0, 16,-5,.21, -5,-48,16,-48],
        idle
    ],
    // Keys 3..5 are hand plants. Descent moves the soles around that palm.
    vault:[
        idle,
        [-5,-33,.47,-.18, -12,0,0, 12,0,0, -19,-39,23,-50],
        [-4,-42,.32,-.24, -14,0,.63, 12,-18,-.24, 16,-68,28,-69],
        [-4,-39,.59,-.18, -13,-6,.66, 13,-23,-.21, 21,-49,28,-55],
        [-4,-32,1.08,-.37, -14,-7,.91, 19,-24,-.32, 14,-30,33,-36],
        [0,-27,1.38,-.52, -13,-14,1.05, 23,-17,-.35, 4,-13,35,-28],
        [5,-32,1.01,-.34, -12,-19,.82, 20,-8,-.21, 1,-26,35,-42],
        [1,-41,.39,-.07, -14,-8,.46, 16,-2,-.13, -15,-46,29,-56],
        [-3,-32,.54,-.21, -13,0,0, 16,0,0, -17,-40,29,-42],
        [-2,-43,.21,-.04, -11,-2,.21, 12,0,0, -12,-44,18,-45],
        idle
    ]
};

function fromKey(v) {
    const [x,y,lean,nod,l,h,fa,r,k,ra,a,b,c,d]=v;
    return {hip:[x,y],lean,nod,front:[l,h],rear:[r,k],fa,ra,nearHand:[a,b],farHand:[c,d]};
}

export function actionPose(clip,t) {
    const n=t*(keys[clip].length-1);
    const p=fromKey(sample(keys[clip],n));
    const wave=sin(2*PI*t), arc=sin(PI*t);
    const result={...p,wind:.06+.36*arc,wave,lift:6*arc,bend:-.9,reach:-.9,twist:0};
    if (clip==='hammer') {
        if (n>.45 && n<7.4) result.hammer=sample([-.8,-1.4,-2.72,-1.81,0,.32,-.58,-1,-1],n);
        result.bend=sample([-.9,-.54,.82,.85,.45,-.56,-.9],n);
    }
    if (clip==='hammer'||clip==='interact') result.twist=sample([0,-.26,-1,-.4,.8,1,.45,.15,0],n);
    if (clip==='vault') {
        result.lift=17*arc;
        result.bend=sample([-.9,-.9,-.65,-.36,-.66,-.9,-.7,-.9],n);
    }
    if (clip==='hurt') {
        result.wind=.06+.29*(1-t);
        result.wave=cos(7*PI*t);
    }
    return result;
}

// 0..2 reach, 3 contact, 4..6 yield, 6/7 breathe, 8..23 climb.
// A planted limb travels 20 px down the body while the root climbs 20 px.
// The free limb accelerates past it; opposite boot and glove change together.
export function climbPose(wall,index) {
    const x=wall?11:0, side=wall?1:0;
    const base={back:!wall,wind:.14,lift:wall?5:17,reach:-.8,bend:wall?-.72:.78,
        frontFold:wall?.59:-.75,rearFold:.78};
    if (index<8) {
        const reach=[
            [-6,-44,.09,-.21, -14,-9,.53, 13,-15,-.19, -18,-51,10,-55],
            [-11,-40,.16,-.31, -13,-10,.64, 10,-19,-.1, -9,-59,12,-74],
            [-14,-37,.19,-.28, -12,-9,.54, 7,-20,.06, x-1,-69,x+2,-79],
            [-8,-38,.27,-.19, -11,-7,.42, 5,-18,.17, -6,-56,x,-61],
            [-6,-32,.19,-.15, -10,-6,.29, 5,-15,.21, x-6,-53,x,-61],
            [-3,-35,.09,-.19, -7,-8,.27, 5,-18,.18, x-4,-55,x,-61],
            [0,-38,.01,-.24, -5,-10,.18, 5,-20,.13, x-3,-55,x,-61],
            [-1,-37,.04,-.21, -5,-10,.18, 5,-20,.13, x-3,-55,x,-61]
        ];
        const p=fromKey(Number.isInteger(index)?reach[index]:sample(reach,index));
        const settle=min(1,max(0,(index-2)/4));
        p.hip[0]-=side*12*settle;
        p.lean+=side*.22*settle;
        p.front[0]+=side*7*settle;
        p.rear[0]-=side*3*settle;
        return {...base,...p,back:!wall && index>=3};
    }
    const phase=(index-8)/16, weight=sin(2*PI*phase);
    function contact(t) {
        const f=t%1, u=max(0,2*f-1);
        return [f*40-40*u*u*(3-2*u),sin(PI*u)];
    }
    const [a,releaseA]=contact(phase), [b,releaseB]=contact(phase+.5);
    const hip=[wall?-12+2*weight:5*weight,-36+2.5*cos(4*PI*phase)];
    const top=wall?-70:-80;
    return {...base,hip,lean:wall?.25-.09*weight:-.16*weight,nod:-.25+.06*weight,
        nearHand:[x-2-(wall?5:12)*releaseB,top+b],farHand:[x+2+(wall?-5:12)*releaseA,top+a],
        front:[wall?2-10*releaseA:-5-6*releaseA,-23+a],
        rear:[wall?2-10*releaseB:4+6*releaseB,-23+b],
        fa:.06+.62*releaseA,ra:.06+.48*releaseB};
}

// One lateral step between stones. During the transfer either palm is
// fixed to its stone by ChurchClimbView. Knees follow the opposite wrist.
export function traversePose(t) {
    const push=t*t*(3-2*t);
    const open=sin(PI*t);
    const span=5+38*min(push,1-push);
    const lift=sin(2*PI*t);
    const left=sample([0,0,.23,.86,1,.43,0,0,0],8*t);
    const right=sample([0,0,0,0,.1,.54,1,.45,0],8*t);
    const sway=sin(2*PI*t);
    return {hip:[-5*sway,-25-5*open+3*right],lean:.22*sway,nod:-.19+.08*sway,
        front:[-9+14*left,-9-13*left],rear:[6+13*right,-15+7*right],
        fa:.22+.48*left,ra:.21*right,back:true,frontFold:-.8,rearFold:.81,
        nearHand:[-span,-61+7*min(0,lift)],
        farHand:[span,-61-9*max(0,lift)],
        bend:.8,reach:-.8,wind:.16,lift:18};
}
