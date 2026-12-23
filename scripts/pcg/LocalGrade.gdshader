shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;
uniform float light;
uniform float warm;
uniform float sat;
uniform float edge;

void fragment() {
    vec3 base = textureLod(scene, SCREEN_UV, 0.0).rgb;
    float luminance = dot(base, vec3(0.2126, 0.7152, 0.0722));
    vec3 result = mix(vec3(luminance), base, sat) * exp2(light * 1.6);
    result *= vec3(1.0 + warm * 0.55, 1.0, 1.0 - warm * 0.55);
    float radius = length(UV * 2.0 - 1.0);
    COLOR = vec4(result, 1.0 - smoothstep(1.0 - edge, 1.0, radius));
}
