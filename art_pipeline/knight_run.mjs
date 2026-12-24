// One 24-pose stride. Match these distances to Knight._pose. At 244 px/s
// the main cycle advances exactly one pose per physics tick.
const RUN = 97.6, STAIRS = 64;
const { sin, cos, PI } = Math;
const mix = (a,b,t) => a + (b-a)*t;
const blend = (a,b,t) => a.map((v,i)=>mix(v,b[i],t));
const ease = x => x*x*(3-2*x);

// Recover heel first, lift the knee, extend, then pull the foot back before
// touchdown. Entries are the ankle's projected x, sole height and boot pitch.
const swing = [
    [-25.8, 2.0,0.62], [-29.1, 4.2,0.81], [-30.1, 7.9,1.00], [-27.9,11.3,1.17],
    [-23.6,13.4,1.27], [-18.5,14.0,1.26], [-13.7,13.2,1.11], [ -8.7,11.9,0.84],
    [ -2.3, 9.9,0.53], [  5.4, 8.7,0.24], [ 13.1, 7.7,0.02], [ 18.3, 5.7,-0.14],
    [ 18.8, 4.0,-0.23],[ 16.4, 1.7,-0.26],
];

function foot(f, side, steps) {
    if (!Number.isInteger(f)) {
        const i=Math.floor(f);
        return blend(foot(i,side,steps),foot((i+1)%24,side,steps),f-i);
    }
    let x, lift, pitch;
    if (f<10) {
        x=5+(2-f)*RUN/24;
        lift=0;
        pitch=[-0.20,-0.02,0,0,0.014,0.03,0.07,0.16,0.28,0.44][f];
    } else {
        [x,lift,pitch]=swing[f-10];
    }
    // Lower tread clearance and a shorter return on the stairs.
    if (steps) {
        x*=STAIRS/RUN;
        lift*=0.59;
        pitch*=0.63;
    }
    if (f<10) {
        // The ankle moves as the sole rolls about the planted heel or toe.
        const pivot=pitch<0?-4:10;
        x+=pivot*(1-cos(pitch))+3*sin(pitch);
    }
    return [x+side*4,-lift,pitch];
}

export function runPose(clip,index) {
    const steps=clip==='stairs', braking=clip==='brake';
    const frame=braking?index-index%4:index;
    const f=(frame+2)%24, angle=f*PI/12;
    const load=sin(2*angle+0.13), flow=cos(angle+0.35);
    // Six possible stop phases, with four frames before the first idle pose.
    const amount=braking?1-ease((index%4+1)/5):
        clip==='start_run'?ease(Math.min(1,index/6)):1;
    const rise=braking?amount**1.5:amount;
    const hip=[-1.9*amount,mix(-49,steps?-45.5+1.35*load:-44.35+1.8*load,rise)];
    const lean=mix(0.025,(steps?0.105:0.215)+0.025*load,amount);
    const nod=mix(0.07,(steps?-0.10:-0.155)-0.02*load,amount);

    // Opposite arm and leg lead. Derive both fists from two rigid 15 px
    // links, so the renderer's elbow IK stays on the same side throughout.
    function hand(side) {
        const drive=-side*flow*(steps?0.6:1);
        const upper=-0.52+drive*.92, lower=upper+1.51+0.12*drive;
        const x=hip[0]+7*side*cos(lean)+20*sin(lean);
        const y=hip[1]+7*side*sin(lean)-20*cos(lean);
        return blend(side===1?[13,-46]:[-8,-42],
            [x+15*(sin(upper)+sin(lower)),y+15*(cos(upper)+cos(lower))],amount);
    }
    const [x,y,fa]=foot((f+12)%24,-1,steps);
    const [u,v,ra]=foot(f,1,steps);
    // At a stop the raised heel comes down before the feet draw together.
    // This keeps the knee from kicking forward on the last recovery frame.
    const draw=braking?amount**0.75:amount;
    const height=braking?amount**4:amount;
    const front=[mix(-9,x,draw),y*height];
    const rear=[mix(9,u,draw),v*height];
    // The leading boot is already planted when leaving idle.
    if (clip==='start_run') rear[0]=u;
    return {
        hip,lean,nod,front,rear,fa:fa*draw,ra:ra*draw,
        nearHand:hand(-1),farHand:hand(1),bend:mix(-0.9,-1,amount),reach:mix(-0.9,-1,amount),
        frontFold:mix(0.9,1,amount),rearFold:mix(0.93,1,amount),
        wind:mix(0.06,steps?0.36:0.96,amount),
        wave:mix(-0.64,sin(2*angle-1.4),amount),lift:amount*(steps?1:3),
    };
}
