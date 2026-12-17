shader_type canvas_item;
render_mode unshaded;

// One lancet set into the existing masonry. 'region' selects a safe part
// of the painted atlas; neither the window nor its leadwork moves with the eye.
uniform vec4 region;
uniform vec2 extent;
uniform vec2 pan;
uniform vec3 mist : source_color;
uniform float clock;
uniform float rain;
uniform float seed;
uniform float call;
uniform float light;

float hash(vec2 p) {
    vec3 q = fract(p.xyx*vec3(.123,.175,.107));
    q += dot(q,q.yxz+19.19);
    return fract((q.x+q.y)*q.z);
}

void fragment() {
    vec2 p = floor(UV*extent)+.5;
    float half_width = extent.x*.5;
    float x = abs(p.x-half_width);
    float cap = half_width*1.37;
    float arc = 1.42*half_width-length(vec2(x+.42*half_width, max(0.,cap-p.y)));
    float edge = min(arc,extent.y-p.y);
    if (edge < 0.) discard;
    vec2 q = (UV-.5)*.72+.5 + pan;
    vec3 c = texture(TEXTURE,region.xy+clamp(q,.001,.999)*region.zw).rgb;
    c = mix(c,mist,.14)*light;

    // Wisps cross the skyline behind the nearer bridges.
    float t = clock*.31+seed;
    vec2 fog = p+pan*extent*.58;
    float h = fog.y/extent.y+.049*sin(t+fog.x*.071)+.046*cos(t*.68+fog.x*.11);
    c += mist*(.15+.05*sin(t*2.))*smoothstep(.4,.95,h);
    // Two distant flights of birds, stirred into a climb by the bells.
    for (int j=0;j<4;j++){
        float i=float(j);
        float fly = fract(.054*clock+seed*.7-i*.081);
        float wing = sin(clock*8.+seed+i);
        vec2 bird = vec2(fly*extent.x+call*5., (.32+.08*sin(i*4.+seed)-.1*fly)*extent.y
                    +sin(clock+i)*3.-call*(9.+4.*i));
        vec2 d = floor(p-bird-pan*extent*.24);
        if (abs(d.x)<4. && abs(d.y-round(wing*abs(d.x)*.68))<.8)
            c *= .21;
    }
    // Individual rain streaks and upward sparks stay inside the openings.
    vec2 a = vec2(p.x+.14*p.y,p.y)+pan*extent*.17;
    vec2 b = vec2(a.x,a.y-clock*155.);
    float line = step(.936,hash(floor(b/vec2(1.,14.))))*step(mod(b.y,14.),5.);
    c += vec3(.34,.59,.71)*rain*line;
    vec2 ash = vec2(p.x+sin(seed+clock+p.y*.08)*2.,p.y+clock*19.);
    float spark = step(.76,hash(floor(ash/13.)))*step(length(mod(ash,13.)-6.),.85);
    c += vec3(.99,.62,.24)*spark*(.49+call);

    // Recess, narrow bronze fillet, and two framing mullions.
    float bar = abs(x-half_width*.72);
    c *= .37+.63*smoothstep(2.,13.,edge);
    c *= .54+.46*smoothstep(0.,3.,bar);
    if (edge<2. || bar<.8) c = vec3(.033,.057,.102);
    if (edge>=2. && edge<3.2) c = mix(vec3(.37,.22,.12),vec3(.97,.73,.37),.34+call*.53);
    if (edge>4. && (abs(p.y-cap)<1. || abs(p.y-extent.y+12.)<1.)) c *= .34;
    COLOR = vec4(c,1.);
}
