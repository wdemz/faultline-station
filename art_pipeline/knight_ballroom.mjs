// Key poses in sole-relative world pixels, facing right. The far glove leads
// the partner. The closer arm stays free for the breastplate salute.
import { writeFileSync } from 'node:fs';

export const ballroomClips = ['offer', 'glide', 'lead', 'twirl', 'sway'];
const { PI, sin, cos, max, min, round } = Math;
function ease(t) {
    t=max(0,min(1,t));
    return t*t*(3-2*t);
}
const mix = (a, b, t) => a.map((v, i) => v+(b[i]-v)*t);
const shift = ([x,y], dx, dy) => [x+dx,y+dy];

export function ballroomPose(clip, t) {
    const arc=sin(PI*t), wave=sin(2*PI*t);
    let hip=[0,-49], lean=0.015, nod=-0.04;
    let front=[-6,0], rear=[6,0], fa=0, ra=0;
    let nearHand=[7,-64], farHand=[28,-67];
    let twist=0, back=false, frontFold=.9, rearFold=.93;
    let wind=0.10, lift=0, bend=-0.90, reach=-1;
    if (clip==='bow') {
        // Hand over heart first, then hinge at the waist. Hold the lowest
        // point for a beat fraction and straighten before lowering the arm.
        const salute=ease(t*5)*ease((1-t)*5);
        const bow=ease((t-0.12)*3.1)*ease((0.88-t)*3.1);
        lean=0.03+0.73*bow; nod=0.23*bow;
        hip=[-4*bow,-49+5*bow];
        const chest=[hip[0]+6*cos(lean)+16*sin(lean),hip[1]+6*sin(lean)-16*cos(lean)];
        nearHand=mix([-5,-41],chest,salute);
        farHand=mix([12,-42],[-5,-43],salute);
        front=[-8-6*salute,-3*salute]; fa=0.48*salute;
        rear=[7,0]; lift=5*bow;
    } else if (clip==='offer') {
        const courtesy=sin(PI*ease(t*1.25)), open=ease((t-0.18)/0.82);
        lean+=.022*(1-open)+.32*courtesy; nod+=.098*(1-open)+.21*courtesy;
        hip=[-5*courtesy,-49+7*courtesy];
        nearHand=mix([-7,-42],[7+2*courtesy,-64+5*courtesy],ease(t*3));
        farHand=mix([14,-46],[28,-67],open);
        farHand[0]+=3*arc;
        const pass=ease(t*2);
        rear=[9-3*pass,-5*sin(PI*pass)]; ra=-.22*sin(PI*pass);
        const close=ease(2*t-1);
        front=[-9+3*close,-6*sin(PI*close)]; fa=.42*sin(PI*close);
        twist=-courtesy;
    } else if (clip==='glide' || clip==='dance') {
        // Step out onto the next key, cross behind the planted boot,
        // then return in reverse order. The hips arrive after the heel.
        const step=ease(t*3.5)*ease((1-t)*3.5);
        const cross=ease((t-.29)*4.8)*ease((.71-t)*4.8);
        const swing=sin(PI*step);
        hip=[13*arc*arc-3*wave,-49+6*step-4*cross];
        rear=[6+14*step,-7*swing]; ra=-.32*swing*wave;
        front=[-6+18*cross,-10*cross]; fa=.86*cross;
        lean+=.19*wave-.09*arc; nod-=.095*wave;
        farHand=shift(farHand,9*arc*arc,4*step-9*cross);
        nearHand=shift(nearHand,hip[0]-20*arc,13*step+6*wave);
        twist=wave;
        wind+=.32*arc; lift=6*step;
        if (clip==='dance') {
            // The one-beat guided turn is unpartnered. Leave the clasp
            // open and return both boots to the standing pose.
            const enter=ease(5*t)*ease(5*(1-t));
            back=t>.32 && t<.68;
            nearHand=mix([-7,-42],[-15+12*wave,-58-16*arc],enter);
            farHand=mix([14,-46],[26+9*arc,-59-14*arc],enter);
            front=mix([-9,0],front,enter); rear=mix([9,0],rear,enter);
            frontFold-=1.45*arc; rearFold-=.58*arc;
        }
    } else if (clip==='lead' || clip==='twirl') {
        const turn=clip==='twirl', up=turn?1:ease(t);
        const circle=turn?arc:0, sweep=turn?wave:0;
        const pass=turn?0:sin(PI*up);
        hip=[5*up+5*sweep-3*pass,-49+2*up+6*pass+2*circle];
        lean+=.08*up-.13*circle+.12*sweep+.1*pass;
        nod-=.17*up+.1*sweep;
        rear=[6+7*up, -6*pass]; ra=-.24*pass+.21*circle;
        front=[-6+19*circle,-13*circle]; fa=.87*circle;
        // Pivot on the forward toe. The partner passes under the high arm
        // while the trailing knee and free shoulder turn in opposite arcs.
        twist=sweep-.62*pass;
        frontFold-=1.62*circle;
        back=turn && t>.36 && t<.64;
        farHand=[28-3*up+4*sweep,-67-23*up+3*pass];
        nearHand=mix([7,-64],[-13+23*circle+7*sweep,-48-15*circle],up);
        wind+=.17*up+.29*circle; lift=12*circle;
    } else if (clip==='sway') {
        const lower=arc*arc;
        const advance=ease(t*3.5)*ease((1-t)*3.5);
        hip=[10*lower-3*wave,-49+12*lower];
        lean+=.3*lower+.1*wave; nod+=.12*lower;
        const brace=ease((t-.29)*4.8)*ease((.71-t)*4.8);
        front=[-6-5*brace,-3*brace]; fa=.59*brace;
        rear=[6+15*advance,-6*sin(PI*advance)]; ra=-.26*sin(PI*advance);
        farHand=shift(farHand,-2*lower,-14*arc);
        nearHand=shift(nearHand,25*lower,11*lower);
        twist=.92*lower;
        wind+=.24*lower; lift=7*lower;
    }
    return {hip,lean,nod,rear,front,fa,ra,nearHand,farHand,wind,wave,lift,bend,reach,
        twist,back,frontFold,rearFold};
}

// Rebuild contact markers with the sheet so the dancer's articulated palm
// follows the exact pixel frame even when the score is paused or reversed.
export function writeGloveTrack(frames) {
    const rows=ballroomClips.map(clip => {
        const positions=Array.from({length:frames},(_,n)=>ballroomPose(clip,n/(frames-1)).farHand.map(round));
        return '  "'+clip+'": '+JSON.stringify(positions);
    });
    writeFileSync('assets/descent/player/knight_gloves.json','{\n'+rows.join(',\n')+'\n}\n');
}
