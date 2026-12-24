shader_type canvas_item;
render_mode unshaded;

uniform sampler2D window_mask : filter_nearest, repeat_disable;
uniform sampler2D sky : source_color, filter_nearest, repeat_disable;
uniform sampler2D islands : source_color, filter_nearest, repeat_disable;
uniform float wall_uv_height = 1.0;
uniform float camera_travel = 0.0;
// The ward was repainted after the long night: the stone is kept in damp shadow
// while the view outside is a blood-lit, smoke-stained city of crooked spires.
uniform float vista_exposure = 0.80;
uniform float wall_dim = 0.82;

void fragment() {
    vec2 wall_uv = UV / vec2(1.0, wall_uv_height);
    float opening = texture(window_mask, wall_uv).r;
    if (opening > 0.0) {
        // The vista has 88 pixels of horizontal overscan beyond the visible arches.
        vec2 view = vec2((wall_uv.x * 1088.0 + 44.0) / 536.0, wall_uv.y);
        float sky_shift = round(clamp(camera_travel * 0.07, -16.0, 16.0)) / 536.0;
        // Keep the cathedral clear of the hanging lantern at the checkpoint.
        float island_shift = round(clamp(camera_travel * 0.24 - 22.0, -42.0, 42.0)) / 536.0;
        vec3 distant = texture(sky, view - vec2(sky_shift, 0.0)).rgb;
        vec4 near_land = texture(islands, view - vec2(island_shift, 0.0));
        vec3 vista = mix(distant, near_land.rgb, near_land.a) * vista_exposure;
        COLOR.rgb = mix(COLOR.rgb * wall_dim, vista, opening);
    } else {
        COLOR.rgb *= wall_dim;
    }
}
