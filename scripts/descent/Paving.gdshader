shader_type canvas_item;
render_mode unshaded;
uniform float period;
uniform float arena;
uniform float altar;
uniform sampler2D stone_art : source_color, filter_linear;
uniform sampler2D sand_art : source_color, filter_nearest;
varying vec2 world;

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(17.13, 97.4))) * 438.51);
}

vec3 paving_pixel(float x, float v, float y, float row, float start, float count) {
    float run = sin((x - 320.0) * 6.283185 * 5.0 / period);
    float u = (x - 320.0 - run * (y - start) * 0.55) * count / period + 0.5 * mod(row, 2.0);
    float joint = fract(u) * period / count;
    float d = min(joint, y - start);
    float slab = hash(vec2(mod(floor(u), count), row));
    float grit = hash(vec2(x, y));
    float lamp = pow(max(0.0, cos(6.283185 * x * 16.0 / period)), 4.0);
    float gold = exp(-pow(abs(x - 320.0) / 263.0, 2.0));
    float red = exp(-pow(abs(x - altar) / 260.0, 2.0));
    float scatter = 13.0 * sin(0.16 * y) + 6.0 * sin(0.39 * y) + (grit - 0.5) * 48.0;
    float sand = 1.0 - smoothstep(198.0, 367.0, abs(x - arena) - 0.6 * y + scatter);
    vec3 rock = vec3(0.145, 0.101, 0.165) + vec3(0.155, 0.091, 0.12) * slab;
    rock += vec3(0.18, 0.104, 0.017) * gold + vec3(0.11, 0.014, 0.08) * red;
    rock += vec3(0.14, 0.066, 0.03) * lamp * (1.0 - v);
    rock *= d < 1.0 ? 0.37 : (d < 2.0 ? 1.24 : 1.0);
    vec3 earth = texture(sand_art, vec2(clamp(0.5 + (x - arena) / 1024.0, 0.0, 1.0), 0.52 + v * 0.47)).rgb;
    rock += texture(stone_art, vec2(fract(x * 6.0 / period), 0.26 + 0.735 * v)).rgb * 0.16;
    vec3 paint = mix(rock, earth, sand);
    paint += (grit - 0.5) * 0.024;
    return paint;
}

void fragment() {
    float y = floor(UV.y * 108.0);
    // Project each course into a whole number of stones around the ring.
    float row = floor(log(1.0 + y / 52.0) * 5.0);
    float start = 52.0 * (exp(row / 5.0) - 1.0);
    float count = round(128.0 * exp(-row * 0.16));
    // Filter between fixed pixel centers, matching the gallery's horizontal scroll.
    float column = world.x - 0.5;
    float x = floor(column);
    vec3 left = paving_pixel(mod(x, period), UV.y, y, row, start, count);
    vec3 right = paving_pixel(mod(x + 1.0, period), UV.y, y, row, start, count);
    vec3 paint = mix(left, right, fract(column));
    float shadow = smoothstep(0.0, 18.0, y);
    COLOR = vec4(paint * (0.51 + 0.49 * shadow) * (1.0 - 0.28 * UV.y), 1.0);
}
