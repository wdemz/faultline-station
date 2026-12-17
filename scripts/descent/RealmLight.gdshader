shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 sunlight : source_color = vec3(1.0,0.81,0.58);
uniform bool descent = false;
uniform bool depths = false;
uniform float duel = 0.0;
// World coordinates of the top-left pixel, camera scale, and walking plane.
uniform vec4 view_floor = vec4(0.);
uniform float clock = 0.;
uniform float polish = 0.;
uniform bool water = false;
uniform bool quay = false;
uniform bool gallery = false;

float grit(vec2 p) {
    vec3 q = fract(p.xyx * vec3(.1031,.11369,.13787));
    q += dot(q,q.yzx+19.19);
    return fract((q.x+q.y)*q.z);
}

// Break reflections into short horizontal facets. Local stone, rain and sand
// keep different amounts of the reflected colour. Never refract the actor.
vec3 floor_light(vec3 paint, vec2 p, float depth, vec2 uv, vec2 texel) {
    float strength = polish;
    if (quay) strength *= 1.-smoothstep(940.,1060.,p.x);
    if (gallery) {
        float sand = 1.-smoothstep(225.,350.,abs(p.x-1408.));
        strength *= 1.-sand*.91;
    }
    float grain = grit(vec2(floor(p.x*.13),p.y));
    float wave = sin(p.y*1.7 + clock*3.3 + sin(p.x*.048 + clock)) +
                 .65*sin(p.y*.72 - clock*2.3 + p.x*.031);
    float jitter = (grain-.5)*3. + wave*(water ? 2.7 : 1.3);
    vec2 delta = vec2(round(jitter), -depth*2.65 + round(wave*1.4));
    vec2 mirror = uv + delta*texel/view_floor.z;
    vec3 reflected = texture(scene, mirror).rgb;
    float gloss = (.82+.23*wave+.27*grain)*(1.-smoothstep(0.,67.,depth));
    float t = strength*gloss*smoothstep(0.,2.,depth);
    paint = mix(paint, reflected * vec3(.80,.91,1.06), t);
    float spark = smoothstep(.55,1.,max(reflected.r,reflected.g));
    return paint + reflected * t * spark * (.26+.64*grain);
}

vec3 hall_light(vec3 c, vec2 p, float h) {
    // A light net on the steps, stretched along the pool's perspective.
    float pool = smoothstep(-65.,-24.,h)*(1.-smoothstep(19.,46.,h));
    if (pool > 0.) {
        vec2 v = vec2(p.x*.071, p.y*.27);
        float a = sin(v.x + sin(v.y+clock*.91)) + sin(v.y+sin(v.x*.72-clock*.6));
        float b = sin(v.x*.56+v.y*.74+clock*.82)+cos(v.y*1.32-clock*.69);
        float line = min(abs(a),abs(b)*1.35);
        c += vec3(.24,.76,.79) * (1.-smoothstep(.015,.18,line))*pool*.22;
    }
    return c;
}

void fragment(){
    vec2 uv = SCREEN_UV;
    vec2 step_px = SCREEN_PIXEL_SIZE * 2.6;
    vec3 c = texture(scene, uv).rgb;
    vec3 haze = vec3(0.0);
    for (int i=0; i<8; i++){
        float a = float(i)*0.78539816;
        vec2 offs = vec2(cos(a),sin(a))*step_px;
        vec3 ray = texture(scene,uv+offs).rgb;
        haze += ray*smoothstep(.70,1.,dot(ray,vec3(.31,.56,.13)));
    }
    float luma = dot(c,vec3(.299,.587,.114));
    vec2 p = (uv-0.5)*2.;
    float edge = smoothstep(.48,1.6,dot(p,p));
    c = mix(c,vec3(luma),.065);
    c += vec3(.018,.027,.061)*(1.-luma)*(1.-luma);
    c += sunlight*(.052*luma*luma+haze*.033);
    c *= 1.-.32*edge;
    if (descent) {
        vec2 pixel = floor(view_floor.xy + uv/SCREEN_PIXEL_SIZE*view_floor.z);
        float h = pixel.y-view_floor.w;
        if (polish > 0. && h > 0. && h < 67.)
            c = floor_light(c,pixel,h,uv,SCREEN_PIXEL_SIZE);
        if (water) c = hall_light(c,pixel,h);
        // Pull soft backgrounds and crisp foregrounds onto the same tonal scale.
        vec2 dx = vec2(SCREEN_PIXEL_SIZE.x,0.);
        vec2 dy = vec2(0.,SCREEN_PIXEL_SIZE.y);
        vec3 local = (texture(scene,uv-dx).rgb+texture(scene,uv+dx).rgb+
                      texture(scene,uv-dy).rgb+texture(scene,uv+dy).rgb)*.25;
        float detail = luma-dot(local,vec3(.299,.587,.114));
        c += clamp(detail*.48,-.036,.032)*(1.-smoothstep(.12,.46,abs(detail)));
        float mid = smoothstep(.035, .42, luma) * (1. - smoothstep(.45, .79, luma));
        vec3 ink = depths ? vec3(.11,.085,.198) : vec3(.059,.099,.193);
        float shade = 1.-smoothstep(.055,.52,luma);
        c = mix(c, ink, .32*shade);
        c += (c - vec3(luma))*.115*mid;
        c = (c-.34)*1.13+.34;
        c += vec3(.068,.028,-.034)*smoothstep(.48,.91,luma);
        // Soft shoulder on stained glass, metal and candle flames.
        vec3 hot = max(c-.81,vec3(0.));
        c -= hot*hot/(hot+.35);
        c += .014*mid*(grit(pixel)-.5);
        c *= 1.-.23*edge-duel*(.19*edge+.13*(1.-smoothstep(.25,.8,uv.y)));
    }
    COLOR = vec4(c,1.);
}
