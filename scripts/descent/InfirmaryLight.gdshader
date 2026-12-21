shader_type canvas_item;
render_mode unshaded;

uniform sampler2D room_screen : hint_screen_texture, filter_nearest;
uniform float opening = 0.0;
uniform float split = 0.0;
uniform float gallery_width = 0.0;
varying vec2 room;

void vertex() {
    room = VERTEX - vec2(gallery_width, 0.0);
}

void fragment() {
    vec3 paint = texture(room_screen, SCREEN_UV).rgb;
    vec2 p = floor(room);
    if (p.x < -68.0) {
        // Both lanterns share their flicker with the glints between paving joints.
        float x = p.x + gallery_width;
        float lamp = x < 225.0 ? 125.0 : 325.0;
        float pulse = 0.75 + 0.16 * sin(TIME * 3.2 + lamp) + 0.09 * sin(TIME * 7.5 + lamp);
        vec2 delta = vec2(x - lamp, p.y - 109.0);
        float halo = 1.0 - smoothstep(0.0, 36.0, length(delta));
        float glint = 1.0 - smoothstep(0.0, 1.0, length(vec2(delta.x / 23.0, (p.y - 284.0) / 52.0)));
        glint *= smoothstep(258.0, 270.0, p.y) * paint.b;
        paint += vec3(1.0, 0.59, 0.19) * pulse * (0.31 * halo * halo + 0.24 * glint) * (1.0 - paint);
    }
    float gray = dot(paint, vec3(0.299, 0.587, 0.114));
    float bedside = 1.0 - smoothstep(16.0, 126.0, length((p - vec2(592.0, 226.0)) * vec2(0.85, 1.0)));
    float window = 1.0 - smoothstep(22.0, 140.0, length(p - vec2(584.0, 70.0)));
    float spill = smoothstep(180.0, 640.0, p.x);

    // The light fans out below the sill. Project the tracery through the haze.
    float depth = max(p.y - 96.0, 0.0);
    float across = (p.x - 584.0 + depth * 0.52) / (1.0 + depth * 0.009);
    float beam = (1.0 - smoothstep(9.0, 26.0, abs(across))) *
        smoothstep(89.0, 120.0, p.y) * (1.0 - smoothstep(264.0, 345.0, p.y));
    beam *= 0.58 + 0.42 * smoothstep(0.0, 4.0, abs(across));
    float pool = 1.0 - smoothstep(0.0, 1.0, length((p - vec2(485.0, 292.0)) / vec2(116.0, 22.0)));
    float radiance = 0.19 * beam + 0.11 * window + 0.065 * pool + 0.064 * bedside;
    vec3 night = paint * mix(vec3(0.53, 0.63, 0.76), vec3(0.95, 0.94, 1.0), bedside);
    vec3 daylight = paint * vec3(0.90, 0.96, 1.0) + vec3(0.024, 0.032, 0.046);
    daylight += vec3(1.0, 0.94, 0.81) * radiance * (1.0 - gray);
    vec3 lit = mix(night, daylight, opening);
    // Let the moonlight fade under the cluster of piers at the ward entrance.
    float moon = 1.0 - smoothstep(-104.0, 116.0, p.x);
    lit = mix(lit, paint * vec3(0.91, 0.95, 1.0), moon);

    // Let the central pier separate deep blacks from the window's reflected light.
    float sunlit = smoothstep(252.0, 431.0, p.x + (p.y - 180.0) * 0.18);
    float silver = pow(gray, mix(1.34, 0.60, sunlit)) * mix(0.94, 1.09, sunlit);
    silver = mix(silver, pow(gray, 0.86), moon);
    silver += (radiance * 1.35 + spill * 0.07 + sunlit * 0.13 + bedside * 0.06) * (1.0 - gray);
    silver += 0.16 * silver * (1.0 - silver) * (2.0 * silver - 1.0);
    silver = clamp(silver, 0.0, 1.0);
    vec3 mono = mix(vec3(0.012, 0.018, 0.032), vec3(1.0, 0.99, 0.95), silver);
    float distance_from_gift = length((p - vec2(52.0, 254.0)) * vec2(1.0, 0.85));
    float wave = split * 815.0 - 150.0;
    float fade = smoothstep(distance_from_gift - 150.0, distance_from_gift, wave);
    vec3 result = mix(lit, mono, fade);
    COLOR = vec4(result, 1.0);
}
