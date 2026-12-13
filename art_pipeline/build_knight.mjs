// Original pixel animation for the knight. Run with Node 22.15+ from the project root.
// Coordinates are in world pixels relative to the soles. Draw in whole pixels so the
// same atlas works in the 640x360 viewport and the zoomed-in piano room.
import { writeFileSync } from 'node:fs';
import { deflateSync, crc32 } from 'node:zlib';

const { sin, cos, PI, round, floor, max, min, sqrt, hypot } = Math;
const tau = 2 * PI;
const W = 208, H = 112, X = 76, Y = 104, FRAMES = 12;
const clips = ['idle', 'run', 'jump', 'fall', 'land', 'double_jump', 'dash', 'wall', 'climb',
    'swing', 'hurt', 'death', 'interact', 'pickup', 'hammer',
    'vault', 'dance', 'bow', 'traverse', 'lever', 'stairs', 'mantle'];
const strikes = ['attack','air_attack','bell'];
const ink = '100f23', night = '1b1c32', deep = '30304a', slate = '424862', steel = '627693';
const blue = '88a8be', mist = 'bad5dd', silver = 'e4f3eb', white = 'fffce7';
const bronze = '6c3c36', brass = 'b46c3d', sun = 'f5b959', light = 'ffe59a';
const wine = '400e2a', shade = '761636', red = 'b41f3d', fire = 'ec4245', rose = 'ff8960';
const teal = '087686', ice = '4be5e3', frost = 'c4fffa';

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

// Vented sallet, gilt wing at the hinge and a divided horsehair crest.
function helmet(p, angle, wind, wave, back, faint) {
    at(p, angle);
    const f = -19 - wind*10, h = -4 - wind*6 + wave*3;
    poly(ink,1,-6, -2,-11,-9,-12,-14,-10, f,h-1, f-2,h+3,-13,h, -8,-5,-4,-6);
    poly(shade,0,-6,-2,-10,-8,-11,-13,-9, f+1,h, f,h+1,-10,h-2, -6,-7);
    poly(red,-1,-7,-5,-10,-11,-9,f+2,h,-11,h-3,-6,-6);
    line(fire,-2,-10,-8,-11,-13,-9, f,h-1);
    line(rose,-5,-10,-8,-10); line(fire,-11,h-3,-17,h+1);
    poly(bronze,-3,-6,-3,-9,0,-10,2,-6); line(sun,-2,-9,0,-9,1,-7);
    poly(ink,-7,-4,-4,-7,2,-8,6,-6,8,-3,8,1,7,5,4,8,-4,6,-8,2);
    poly(steel,-6,-4,-3,-6,2,-7,6,-5,7,-2,5,3,-3,5,-7,1);
    poly(blue,-4,-4,0,-6,4,-6,7,-3,7,-1,-2,-2);
    poly(mist,-1,-5,2,-6,5,-5,6,-3,2,-2);
    line(white,-3,-6,1,-7,4,-6,5,-5); line(silver,2,-5,4,-4);
    poly(slate,-6,-2,-1,-1,2,5,-4,5,-7,1);
    line(blue,-6,-4,-7,0,-6,2);
    if (back) {
        line(ink,-7,1,-3,3,3,3,7,1);
        line(brass,-6,3,-2,5,4,4,6,3);
        line(mist,1,-6,2,-4,2,0);
        return;
    }
    poly(ink,-3,-2,2,-2,9,-1,9,1,7,6,4,8,-1,5);
    poly(steel,-2,0,6,2,8,1,6,5,4,7,0,5);
    poly(blue,2,2,7,2,5,6,3,5);
    line(silver,8,1,7,4,4,7); line(mist,1,2,5,3);
    line(deep,0,2,0,4); line(slate,2,3,2,5);
    line(brass,5,2,5,6); line(light,6,2,6,4);
    line(night,-2,-1,8,0); line(ink,-1,0,7,1);
    if (!faint) {
        line(teal,0,0,6,1); line(ice,2,0,5,0); line(frost,4,0);
    }
    line(bronze,-4,-3,7,-2,9,-1);
    line(light,-2,-3,7,-2); line(sun,3,-6,5,-3);
    poly(bronze,-3,2,-9,-1,-11,-6,-7,-4,-3,-3,-1,0);
    line(sun,-10,-5,-7,-2,-4,-1); line(light,-9,-4,-5,-3);
    line(brass,-8,0,-4,2); line(sun,-6,0,-4,1);
    line(ink,-3,-1,-3,1); line(white,-3,0);
}

// The hem and its embroidery share a moving edge. Wind pulls the cape back
// while the different phases at the shoulder and tail give it a trailing fold.
function cloak([x,y], wind, wave, lift, back) {
    at([x,y]);
    const a = -15 - wind*23 + wave*3;
    const b = 32 - wind*19 - lift + wave*2;
    const k = a*0.57, j = b*0.43-2;
    const r = back ? 9 : 2;
    poly(ink,1,-1,-7,-2,k-4,j-3,a+2,b-8,a-3,b+1,a+6,b-1,a+5,b+2,
        a+15,b, r-2,b+1, r+1,12,6,2);
    poly(wine,-2,0,-7,0,k-3,j-2,a+3,b-8,a-1,b, a+8,b-3,a+7,b+1,
        a+15,b-2,r-3,b,r,10,5,3);
    poly(shade,-4,-1,-7,0,k-3,j-1,a+4,b-7,a,b-1,a+8,b-5,a+7,b-2,
        k+7,j+6,1,6);
    poly(red,-4,0,k-2,j,a+3,b-5,a+7,b-9,k+3,j+1);
    poly(red,k+6,j+2,a+9,b-2,a+14,b-6);
    line(fire,-5,0,k-3,j-2,a+3,b-8,a+1,b-4);
    line(rose,k-4,j,k-5,j+2);
    line(brass,a+3,b-3,a+8,b-6,a+9,b-4,a+14,b-6);
    line(sun,a+4,b-4,a+6,b-5);
    if (back) {
        poly(red,-6,0,6,2,5,18,-3,25,-7,13);
        line(fire,-5,2,-1,10,-3,19);
        line(brass,-6,10,-1,14,5,9);
        gem(-1,12);
    }
}
function cuirass(p,angle) {
    at(p,angle);
    poly(ink,-7,-13,-3,-16,5,-15,10,-11,9,-6,6,-1,8,5,0,9,-10,6,-7,-3);
    poly(slate,-6,-12,1,-15,8,-12,8,-7,4,-1,0,1,-6,-3);
    poly(steel,-5,-10,-1,-14,7,-12,8,-9,4,-5,0,-6);
    poly(blue,1,-12,6,-12,8,-9,5,-6);
    line(silver,4,-12,7,-11,8,-9); line(mist,5,-11,6,-8);
    line(night,-4,-6,3,-3,7,-5);
    line(blue,-4,-5,3,-2,6,-4);
    line(brass,-3,-10,3,-7,8,-10); line(sun,1,-9,4,-8,7,-10);
    gem(3,-9);
    poly(deep,-7,0,6,0,7,4,1,8,-8,5);
    poly(steel,-6,0,-2,1,-3,6,-8,4);
    line(blue,-6,1,-8,4,-4,5); line(slate,6,1,7,4,4,5);
    poly(wine,-2,1,4,1,4,7,1,10,-2,7);
    poly(red,0,1,3,1,3,7,1,9);
    line(sun,0,7,1,8,3,6);
    line(ink,-6,0,6,0); line(bronze,-6,-1,5,-1);
    line(brass,-4,-1,-1,-1); line(sun,1,-1,3,-1);line(light,2,0);
    poly(wine,-9,-13,-5,-18,5,-17,8,-14,6,-12,1,-12);
    poly(red,-8,-14,-5,-17,6,-16,7,-14,3,-13);
    line(fire,-7,-16,-5,-17,3,-15,6,-15);
    line(rose,-6,-16,-4,-16);
}
function shoulder(p,far) {
    at(p);
    poly(ink,-6,2,-5,-3,-2,-5,2,-5,5,-2,6,2,2,5,-5,4);
    poly(far?deep:steel,-5,2,-4,-2,-2,-4,2,-4,4,-2,5,1,1,3);
    poly(far?steel:blue,-3,-2,0,-4,2,-3,4,0,0,1);
    line(far?blue:silver,-4,-2,-2,-4,1,-4,3,-3);
    line(far?slate:white,0,-3,2,-2); line(far?slate:mist,1,-1,2,-1);
    line(brass,-5,1,0,3,5,1); line(far?brass:light,-4,1,-1,2);
    line(slate,-4,3,0,4,3,3);
}
function joint(a,b,len,side) {
    const dx=b[0]-a[0], dy=b[1]-a[1], d=max(1,hypot(dx,dy));
    const h=sqrt(max(0,len*len-d*d/4))*side;
    return add(lerp(a,b,0.5),dy/d*h,-dx/d*h);
}
function plate(a,b,r,far) {
    const [x,y]=a, dx=b[0]-x, dy=b[1]-y, d=hypot(dx,dy);
    at(a,Math.atan2(-dx,dy));
    poly(ink,-r,-1,r-1,-1,r,1,r-1,d+1,-r+1,d,-r,3);
    poly(far?deep:slate,-r+1,0,r-2,0,r-1,2,r-2,d,-r+2,d-1,-r+1,3);
    poly(far?slate:steel,-1,1,r-1,2,r-2,d-2,0,d-1);
    line(far?steel:blue,-r+1,1,-r+2,d-3);
    line(far?blue:mist,0,1,r-1,2,r-2,4);
    if(!far) line(silver,0,2,1,2);
    line(far?night:deep,-r+2,d-2,r-2,d-1);
}
function leg(hip,sole,far,angle,fold=1) {
    const ankle=add(sole,0,-3);
    const knee=joint(hip,ankle,11.6,fold);
    plate(hip,knee,4,far);
    plate(knee,ankle,3,far);
    at(knee);
    poly(ink,-3,-1,1,-4,4,-1,3,2,0,3,-3,2);
    poly(far?slate:steel,-2,-1,1,-3,3,-1,2,1,0,2,-2,1);
    line(far?blue:silver,0,-2,2,-1);
    line(far?bronze:sun,-1,1,1,1,2,0);
    at(ankle,angle);
    poly(ink,-3,-1,2,-1,4,0,6,1,6,2,-3,2);
    line(far?deep:steel,-2,0,2,0,4,1,-2,1);
    line(far?steel:mist,0,0,2,0,4,1); line(brass,-2,-1,0,-1);
}
function arm(base,hand,far,bend) {
    const elbow = joint(base,hand,10.4,bend);
    plate(base,elbow,3,far);
    plate(elbow,hand,3,far);
    shoulder(base,far);
}
function glove(p,far) {
    at(p);
    poly(ink,-3,-2,1,-3,3,-1,3,1,1,3,-2,2);
    poly(far?deep:slate,-2,-1,0,-2,2,-1,2,1,-1,2);
    line(far?steel:mist,-2,-1,0,-2,2,-1);
    line(far?slate:blue,0,0,2,0);line(brass,-2,1,0,2);
}

// Blade and the arc of its enchanted edge. At column 6 the tip of the
// crescent reaches x=120, centered 34 pixels above the floor.
function sword(p,a,length) {
    at(p,a);
    const l=length;
    poly(ink,-8,-1,3,-2,8,-4,l-9,-2,l,0,l-9,3,8,4,4,2,-8,1);
    poly(steel,5,-1,8,-3,l-9,-1,l-2,0,l-9,2,8,3,5,1);
    poly(blue,6,0,10,-2,l-3,0,9,2);
    line(frost,7,-2,10,-3,l-9,-2,l-1,0);
    line(white,9,-2,l-10,-1); line(silver,8,3,l-9,2);
    line(teal,11,0,l-10,0); line(ice,12,0,25,0);
    line(brass,-7,0,4,0);
    poly(ink,9,-8,6,-1,9,8,4,6,2,-1,4,-6);
    line(brass,8,-7,4,-4,3,1,5,6,8,7);
    line(light,7,-6,5,-4,4,0,6,5);
    gem(5,0); gem(-7,0);
}
function arc(n, diving) {
    if (n<5 || n>9) return;
    at([0,-34]);
    const start = (diving ? [-2.5,-1.65,-0.62,0.23,0.71] : [-2.9,-2.4,-1.4,-0.6,0.1])[n-5];
    const end = (diving ? [-0.25,1.34,1.77,2.05,2.4] : [-0.53,0.18,0.67,1.48,2.2])[n-5];
    function ribbon(r,width,c,skip=0) {
        const pts=[];
        for(let i=0; i<=42; i++) {
            const t=i/42, a=mix(start+skip,end,t);
            pts.push([8+cos(a)*r, sin(a)*r*0.31]);
        }
        for(let i=42; i>=0; i--) {
            const t=i/42, a=mix(start+skip,end,t), b=r-width*sin(PI*t)*t;
            pts.push([8+cos(a)*b, sin(a)*b*0.31]);
        }
        poly(c,...pts.flat());
    }
    const r = [83,111,108,99,82][n-5];
    ribbon(r,32,teal);
    ribbon(r,21,ice,0.22);
    ribbon(r,10,frost,0.3);
    ribbon(r,4,white,0.63);
    ribbon(r-31,3,ice,0.85);
    if(n===6) glint(117,-34,3);
    if(n===7) glint(diving ? 76 : 107,diving ? -10 : -23,3);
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
    if (n===5) {
        poly(ice,26,-11,48,-23,63,-41,59,-30,41,-16);
        line(white,43,-18,55,-29,65,-45);
    } else if (n===6 || n===7) {
        const y=n===6 ? -85 : -91;
        poly(teal,-12,y,13,y-5,51,y-7,79,y-4,92,y+1,67,y+3,33,y);
        poly(ice,-12,y,18,y-5,60,y-5,84,y-1,45,y+2,22,y+1);
        line(frost,-9,y,20,y-5,58,y-6,87,y);
        line(white,0,y,27,y-3,53,y-3,74,y-1);
        line(ice,11,y+4,45,y+5,75,y+3);
        glint(24,y,3); glint(64,y+1,2);
    } else if (n===8) {
        glint(30,-94,2); glint(58,-96,1);
    }
}

// Two-link limbs are posed by hands and soles. A planted boot moves backwards
// at world speed through the support portion of the cycle.
function pose(clip,n) {
    const t=n/(FRAMES-1), u=n/FRAMES, s=sin(t*PI), b=sin(u*tau), c=cos(u*tau);
    const breath=round(0.8*b);
    let hip=[0,-25], lean=0.04, nod=0, rear=[6,0], front=[-7,0], fa=0, ra=0;
    let nearHand=[-5,-20+breath], farHand=[10,-23+breath];
    let wind=0.06, wave=b, lift=0, back=false, bend=-0.74, reach=-0.78;
    let blade, hammer, faint=false, flying=false;
    if (clip==='idle') {
        lean+=c*0.025; nod=b*0.055; hip[1]+=breath;
    } else if (clip==='run' || clip==='stairs') {
        const step = clip==='stairs';
        const stride=step?8:17;
        const feet = phase => {
            const f=phase%1;
            if(f<0.4) return [stride*(1-f*5),0,0];
            const z=(f-0.4)/0.6;
            return [-stride*cos(z*PI)-4*sin(2*z*PI), -(step?9:14)*sin(z*PI), 0.96*sin(z*2*PI)*(1-z)];
        };
        const [x,y,a]=feet(u),[x2,y2,a2]=feet(u+0.5);
        front=[x,y]; rear=[x2,y2]; fa=a; ra=a2;
        hip=[-2,-23+2*sin(2*u*tau)]; lean=step?0.13:0.31; nod=-0.12;
        wind=step?0.25:0.95; wave=sin(2*u*tau-1);
        nearHand=[-3-14*c,-22-9*max(0,-c)-3*Math.abs(c)];
        farHand=[6+13*c,-23-10*max(0,c)];
    } else if (['jump','double_jump','fall','vault'].includes(clip)) {
        const down=clip==='fall', vault=clip==='vault';
        const fold=down?0.8-0.7*t:vault?s:0.5+0.45*s;
        lean=down?0.07:vault?0.15+0.74*s:0.3; nod=down?0.2:-0.18;
        hip=[-2,-24+fold*2]; front=[-13,-5-fold*5]; fa=0.83;
        rear=[7+fold*4,-2-fold*13]; ra=-0.28*fold;
        wind=down?0.6:0.85; lift=down?9+8*t:2; wave=b*0.8;
        nearHand=down?[-18,-37+6*t]:vault?[9+8*s,-24+9*s]:[-14,-26+t*4];
        farHand=down?[18,-34-6*t]:[17,-39-5*fold];
        if(clip==='double_jump') {
            nearHand=[-19,-30-14*s]; farHand=[18,-33-13*s];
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
        const k=sin((0.20+t*0.80)*PI);
        hip=[-3*k,-25+8*k]; lean=0.12+0.55*k; nod=-0.16*k;
        front=[-7-4*k,0]; rear=[6+3*k,0]; nearHand=[1,-20+14*k]; farHand=[12,-24+5*k];
        wind=k*0.58; lift=k*5;
    } else if (clip==='dash') {
        const k=0.6+0.4*s;
        lean=0.86*k; hip=[-6,-20]; nod=-0.34;
        front=[-22,-3]; rear=[10,-2]; fa=0.75; nearHand=[-15,-22]; farHand=[16,-24];
        wind=1.22; wave=b*1.1; lift=5;
        at([0,0]);
        for(let j=0;j<6;j++) {
            const x=-24-((7*n+13*j)%42), y=-6-7*j;
            line(j%2?ice:blue,x,y,x+9+j*2,y); line(white,x+6,y,x+11,y);
        }
    } else if (['climb','wall','traverse','lever'].includes(clip)) {
        back=clip!=='wall'; hip=[-2,-26+2*c]; wind=0.18; lift=3;
        lean=back?0.02:0.28; nod=-0.35;
        front=[-8,-7+6*b]; rear=[6,-7-6*b]; fa=0.37;
        nearHand=[-3,-50+10*b]; farHand=[4,-50-10*b]; bend=0.9; reach=-0.8;
        if(clip==='wall') {
            nearHand=[11,-47+9*b]; farHand=[11,-47-9*b];
            front=[4,-9+6*b]; rear=[4,-9-6*b]; bend=0.82;
        }
        if(clip==='traverse' || clip==='lever') {
            nearHand=[-11+6*c,-61+max(0,6*b)]; farHand=[11-6*c,-61+max(0,-6*b)];
            if (clip==='lever') {
                nearHand=[-4,-61]; farHand=[17+20*sin(-0.52-1.74*t),-57-20*cos(-0.52-1.74*t)];
                hip=[1,-32+10*t]; front=[-8,-8+5*t];rear=[6,-11+4*t];
            }
        }
    } else if (clip==='mantle') {
        // Match the hands to the lip until the forward leg bears the weight.
        const h=-41+40*t, release=smooth(max(0,(t-0.7)/0.3));
        hip=[-3*s,-24+9*s]; lean=0.04+0.65*s; nod=-0.21;
        nearHand=lerp([1,h],[-5,-20],release);
        farHand=lerp([10,h],[10,-23],release);
        rear=[8,min(-17*s,h*t)]; front=[-8,-5*(1-t)]; fa=0.42*(1-t);
        wind=0.22+0.3*s; lift=5*s;
    } else if(clip==='swing') {
        hip=[-3+5*b,-27]; lean=0.10-b*0.2; nod=-0.15;
        front=[-11+10*b,-9-4*c]; rear=[7+7*b,-6+4*c]; fa=0.55;
        nearHand=[0,-61]; farHand=[1,-57]; bend=0.9; reach=-0.72; wind=0.46; lift=4*b;
    } else if(clip==='attack' || clip==='air_attack') {
        flying=clip==='air_attack';
        const k=[0,0.25,0.55,0.7,0.8,0.95,1,1,0.87,0.65,0.35,0][n];
        const strike=[0,0,0,0,0.1,0.6,1,1,0.92,0.7,0.5,0.05][n];
        hip=[-3*k+8*strike,-25+5*k];
        lean=0.09-0.26*k+0.76*strike; nod=-0.14*strike;
        front=[-7-9*k,flying?-10:0]; rear=[6+13*k,flying?-9:0];
        fa=flying?0.96:0; ra=flying?-0.22:0;
        nearHand=[[-9,-37],[-13,-40],[-17,-36],[-18,-30],[-11,-43],[13,-48],
            [27,-34],[25,-28],[20,-23],[13,-23],[6,-24],[-3,-24]][n];
        farHand=[8+5*k+8*strike,-21-7*k-3*strike];
        wind=0.22+0.72*k; lift=1;
        blade=[-2.0,-2.62,-3,-3.36,-2.36,-1.02,0,0.19,0.28,-0.46,-1.55,-2.11][n];
        if(flying && n>=5 && n<=9) {
            nearHand=[[16,-41],[19,-27],[17,-25],[13,-22],[10,-26]][n-5];
            blade=[-0.36,0.86,1.18,0.8,-0.33][n-5];
            lean+=0.16;
        }
        bend=n<5?0.65:-0.68;
    } else if(clip==='bell') {
        const k=[0,0.2,0.5,1,1,0.75,0,0,0,0,0,0][n];
        hip=[-3*k,-25+6*k]; lean=0.04+0.45*k; nod=-0.44*s;
        nearHand=[[-9,-35],[-15,-32],[-15,-22],[-10,-14],[2,-13],[14,-28],
            [18,-44],[13,-49],[6,-49],[0,-44],[-5,-40],[-6,-29]][n];
        blade=[-2.5,-3.23,-3.55,-3.38,-3.22,-0.33,-1.02,-1.52,-1.88,-2.15,-2.32,-2.20][n];
        wind=0.35*s; bend=n<5?0.55:-0.7;
    } else if(clip==='hurt' || clip==='death') {
        faint=clip==='death' && n>=5;
        const k=clip==='hurt' ? 1-t : 1;
        const fall=clip==='death'?smooth(min(1,t*1.36)):0;
        hip=[-2,-24+12*fall]; lean=-0.4*k+1.46*fall; nod=-0.1+0.32*fall;
        front=[-10,0]; rear=[8,0]; nearHand=[3+10*fall,-26+23*fall];
        farHand=[12+11*fall,-28+24*fall]; wind=0.38; lift=15*fall;
    } else if (clip==='hammer') {
        const hit=[0,0,0,0,0.38,1,1,1,0.82,0.64,0.28,0][n];
        hip=[-2,-24+4*hit]; lean=0.04+0.45*hit; nod=-0.1;
        nearHand=[-10+23*hit,-43+9*hit]; farHand=[10,-26]; wind=0.42;
        hammer=-2.1*(1-hit); bend=0.52;
    } else if (clip==='interact' || clip==='pickup' || clip==='bow' || clip==='dance') {
        const k=min(1,s*1.45);
        lean=0.04+0.22*k;
        nearHand=[-4+22*k,-21-15*k]; farHand=[10,-24-4*k];
        if(clip==='pickup') {
            hip=[0,-25+7*s]; lean=0.04+0.6*s;
            nearHand=[0+10*s,-21+17*s]; farHand=[10,-23+9*s]; lift=4*s;
            if(n>=5 && n<=10) glint(13,-8-6*(n-5),2);
        } else if(clip==='bow') {
            lean=0.04+0.75*k; nod=0.2*k;
            nearHand=[3+12*k,-31+3*k]; farHand=[10+5*k,-23+7*k];
        } else if(clip==='dance') {
            lean=-0.14*s; hip=[-1,-25-2*s];
            nearHand=[-6-16*s,-21-18*s]; farHand=[10+10*s,-24-17*s];
            front=[-7-6*s,-6*s]; fa=0.98*s; wind=0.06+0.5*s;
        }
    }
    const move=(a,h)=>add(hip,a*cos(lean)-h*sin(lean),a*sin(lean)+h*cos(lean));
    const head=move(1,-24), near=move(-5,-12), far=move(6,-12);
    if(!back) cloak(move(-4,-15),wind,wave,lift,false);
    leg(move(3,1),rear,true,ra,back?0.48:0.93);
    leg(move(-3,1),front,false,fa,back?-0.72:0.9);
    arm(far,farHand,true,reach); glove(farHand,true);
    if (blade===undefined && !back) {
        at(move(-6,-14),-0.53+lean*0.45);
        poly(ink,-2,-14,2,-14,2,1,-2,4);line(brass,0,-12,0,0);
        line(sun,-3,-6,3,-6); line(bronze,-4,-5,4,-5);gem(0,-13);
    }
    cuirass(hip,lean);
    if(back) cloak(move(0,-14),wind,wave,lift,true);
    helmet(head,lean*0.63+nod,wind,wave,back,faint);
    if (blade!==undefined) {
        const ringing=clip==='bell';
        if (ringing) chime(n);
        else arc(n,flying);
        const length = ringing ? [24,32,37,40,42,48,51,46,42,34,30,24] :
            flying ? [24,34,44,46,46,51,41,33,36,40,32,25] : [24,34,44,46,46,51,59,58,52,40,32,25];
        sword(nearHand,blade,length[n]);
    }
    if(hammer!==undefined) mallet(nearHand,hammer);
    arm(near,nearHand,false,bend); glove(nearHand,false);
    if (clip==='hammer' && n===6) glint(31,-34,3);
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
        if(rgb) rgba.writeUInt32BE(rgb*256+255,(width*4+1)*y+1+x*4);
    }
    writeFileSync(path,Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),
        chunk('IHDR',ihdr),chunk('IDAT',deflateSync(rgba,{level:9})),chunk('IEND',Buffer.alloc(0))]));
}
// Only the broad strokes need the full canvas. Keep the common poses compact.
function sheet(name, rows, w, h, footX, footY) {
    const atlas=[];
    const left=X-footX, top=Y-footY;
    for(const clip of rows) {
        for(let n=0;n<FRAMES;n++) {
            frame.fill(0);
            pose(clip,n);
            if(frame.some((color,i)=>color && (i%W<left || i%W>=left+w || floor(i/W)<top || floor(i/W)>=top+h)))
                throw Error('Pose exceeds atlas bounds: '+clip+' '+n);
            atlas.push(frame.slice());
        }
    }
    writePNG('assets/descent/player/'+name+'.png',FRAMES*w,rows.length*h,
        (x,y)=>atlas[floor(y/h)*FRAMES+floor(x/w)][(top+y%h)*W+left+x%w]);
}
sheet('knight', clips, 112, 88, 68, 82);
sheet('knight_strikes', strikes, W, H, X, Y);

