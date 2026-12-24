// Local corrections layered over the authored two-link IK poses. Angles in degrees.
export const bones = {
    torso:'脊柱', head:'头部', arm:'近侧上臂', elbow:'近侧前臂', wrist:'武器',
    farArm:'远侧上臂', farElbow:'远侧前臂',
    thigh:'近侧大腿', knee:'近侧小腿', foot:'近侧脚掌',
    farThigh:'远侧大腿', farKnee:'远侧小腿', farFoot:'远侧脚掌'
};
export const slots = {...bones, root:'脚底原点', hand:'近侧手', farHand:'远侧手'};
export const rad = Math.PI / 180;
export function turn(p, origin, angle) {
    if (!angle) return p;
    const x=p[0]-origin[0], y=p[1]-origin[1], c=Math.cos(angle), s=Math.sin(angle);
    return [origin[0]+x*c-y*s,origin[1]+x*s+y*c];
}
export function sampleKeys(clip={}, n, count) {
    const {keys={},mode='smooth'}=clip;
    if(keys[n]) return {...keys[n]};
    if(mode==='single') return {};
    let a=Math.floor(n), b=Math.ceil(n);
    while(a>0 && !keys[a]) --a;
    while(b<count-1 && !keys[b]) ++b;
    const prev=keys[a]||{}, next=keys[b]||{};
    if(mode==='hold') return {...prev};
    const t=(n-a)/(b-a), k=t*t*(3-2*t);
    const pose={};
    for(const key of Object.keys({...prev,...next}))
        pose[key]=(prev[key]||0)*(1-k)+(next[key]||0)*k;
    return pose;
}

// A layer can be bound to the character, a clip, or one frame. The same nearest
// neighbour compositor runs in the studio and in the offline atlas compiler.
const decoded=new WeakMap();
export function stamp(layer, socket, plot) {
    const {w,h,x,y,scale,rotation}=layer;
    if(!decoded.has(layer)) decoded.set(layer,Uint8Array.from(atob(layer.rgba), c=>c.charCodeAt(0)));
    const rgba=decoded.get(layer), [pivot,angle]=socket;
    // Align the center pixel of an odd-sized part with its integer joint.
    const [cx,cy]=turn([pivot[0]+x+(w%2)*.5,pivot[1]+y+(h%2)*.5],pivot,angle);
    const c=Math.cos(angle+rotation*rad), s=Math.sin(angle+rotation*rad);
    const ex=(Math.abs(w*c)+Math.abs(h*s))*scale/2;
    const ey=(Math.abs(h*c)+Math.abs(w*s))*scale/2;
    for(let j=Math.floor(cy-ey);j<=cy+ey;j++) for(let i=Math.floor(cx-ex);i<=cx+ex;i++) {
        const u=Math.floor(((i+.5-cx)*c+(j+.5-cy)*s)/scale+w/2);
        const v=Math.floor(((j+.5-cy)*c-(i+.5-cx)*s)/scale+h/2);
        if(u<0 || u>=w || v<0 || v>=h) continue;
        const k=(v*w+u)*4;
        if(rgba[k+3]) plot(i,j,rgba,k);
    }
}
