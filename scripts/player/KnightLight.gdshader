shader_type canvas_item;

uniform vec3 bounce : source_color = vec3(1.0, 0.72, 0.52);
varying vec4 tint;

void vertex() {
    tint = COLOR;
}

void fragment() {
    vec4 ink = texture(TEXTURE, UV);
    float soul = smoothstep(0.18, 0.60, min(ink.g, ink.b) - ink.r);
    float pulse = 0.5 + 0.5 * sin(TIME * 5.0);
    float light = dot(ink.rgb, vec3(0.299, 0.587, 0.114));
    float sky = 1.0 - texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
    // Sample in screen direction so the cool rim stays put when facing flips.
    vec2 side = vec2(sign(dFdx(UV.x)) * TEXTURE_PIXEL_SIZE.x, 0.0);
    float rim = 1.0 - texture(TEXTURE, UV - side).a;
    float warm = 1.0 - texture(TEXTURE, UV + side).a;
    ink.rgb = mix(ink.rgb, vec3(light), 0.09);
    ink.rgb += bounce * (0.055 * (1.0 - light) + sky * 0.25) * (1.0 - light);
    ink.rgb *= mix(vec3(1.0), bounce, 0.14 * light);
    ink.rgb += (vec3(0.10, 0.21, 0.24) * rim + bounce * warm * 0.19)
        * (1.0 - light) * (1.0 - sky * 0.65);
    ink.rgb += soul * vec3(0.09 + pulse * 0.15, 0.12, 0.12);
    COLOR = ink * tint;
}
