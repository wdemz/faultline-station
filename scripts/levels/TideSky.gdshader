shader_type canvas_item;

// The wave travels in screen pixels from the actual bell. Only the sky
// changes palette. Keep all ledges, the knight and the HUD at full contrast.
uniform float tide : hint_range(0, 1) = 0.0;
uniform vec2 source = vec2(320., 140.);
uniform float phase = 0.0;

void fragment(){
    vec2 px = SCREEN_UV / SCREEN_PIXEL_SIZE;
    vec2 offset = (UV - vec2(0.635,0.457)) * vec2(1.7778,1.);
    float radius = length(px - source);
    float wave = tide * 890. - 52. - radius;
    float deep = smoothstep(-48.,48.,wave);
    vec3 ink = COLOR.rgb;
    float l = dot(ink, vec3(.26,.57,.17));
    float sun = exp(-6.3 * length(offset));
    float edge = smoothstep(.15,.86,length(offset*vec2(.82,1.92)));
    float mist = smoothstep(.1,.75,l);
    vec3 warm = mix(vec3(.072,.09,.235),ink, .53+.52*mist);
    warm *= vec3(1.08,.96,.99);
    warm += vec3(.17,.075,.01)*sun;
    warm = mix(warm, warm * vec3(.52,.76,.95) + vec3(.005,.026,.086), .82*edge);
    vec3 sea = mix(vec3(.025,.061,.17),vec3(.086,.29,.52),smoothstep(.18,.59,l));
    sea = mix(sea,vec3(.14,.79,.82),smoothstep(.55,.76,l));
    sea = mix(sea,vec3(.95,1.,.90),smoothstep(.73,.93,l));
    sea += vec3(.02,.27,.28)*sun + vec3(.11,.035,.10)*ink.b;
    sea *= 1. - .44*edge;
    // A subtle aurora follows the parallax painting above the whale.
    vec2 p = floor(UV * vec2(780.0, 440.0));
    float x = p.x + 0.19 * p.y + 6.0 * sin(p.y * 0.025 + phase * 0.25);
    float crest = 108.0 + 18.0 * sin(x * 0.024 + phase * 0.7)
        + 9.0 * sin(x * 0.048 - phase * 0.4);
    float veil = smoothstep(0.0, 104.0, crest - p.y + 94.0)
        * (1.0 - smoothstep(0.0, 13.0, p.y - crest));
    float rays = 0.58 + 0.17 * sin(x * 0.14 + phase) + 0.11 * sin(x * 0.47 - phase)
        + 0.12 * sin(x * 0.08 - phase * 0.63);
    sea += vec3(0.015, 0.22, 0.17) * veil * rays * smoothstep(0.27, 0.48, l);
    float u = offset.x - offset.y*.54;
    float beams = sin(23.*u+phase*.21) + .46*sin(53.*u) + .29*sin(82.*u-phase*.32);
    float shaft = smoothstep(.55,1.65,beams)*(1.-smoothstep(.0,.81,abs(u)))*(1.-smoothstep(.5,.83,UV.y));
    vec3 color = mix(warm,sea,deep);
    color += mix(vec3(.12,.07,.035),vec3(.08,.15,.16),deep)*shaft;
    color += vec3(1.,.83,.49)*(.41*exp(-abs(wave)*.043)+.54*exp(-abs(wave)*.73));
    COLOR = vec4(color,1.);
}
