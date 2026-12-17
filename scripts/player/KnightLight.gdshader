shader_type canvas_item;

uniform vec3 bounce : source_color = vec3(1.0, 0.72, 0.52);
varying vec4 tint;

void vertex() {
    tint = COLOR;
}

void fragment() {
    vec4 ink = texture(TEXTURE, UV);
    // Only the four cloth swatches from build_knight.mjs carry the soul glow.
    // Reflections and echoes use the unlit atlas, including its original mantle.
    ivec3 swatch = ivec3(round(ink.rgb * 255.0));
    float pulse = 0.5 + 0.5 * sin(TIME * 3.0 - UV.y * 220.0);
    if (swatch == ivec3(68, 25, 40)) {
        ink.rgb = vec3(0.06, 0.16, 0.25);
    } else if (swatch == ivec3(121, 37, 46)) {
        ink.rgb = vec3(0.04, 0.34, 0.45);
    } else if (swatch == ivec3(166, 58, 55)) {
        ink.rgb = vec3(0.10, 0.64, 0.68) + pulse * vec3(0.0, 0.12, 0.14);
    } else if (swatch == ivec3(218, 96, 67)) {
        ink.rgb = vec3(0.30 + pulse * 0.38, 0.97, 0.96);
    }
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
    COLOR = ink * tint;
}
