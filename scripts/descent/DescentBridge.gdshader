shader_type canvas_item;
render_mode unshaded;

uniform sampler2D deck : filter_nearest, repeat_disable;
uniform sampler2D sunbeams : filter_nearest, repeat_disable;
uniform float sunlight_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float deck_top;
uniform float ground_strip_top;
uniform float sky_offset;

varying vec2 bridge_position;
varying vec4 tint;

void vertex() {
	bridge_position = VERTEX;
	tint = COLOR;
}

vec4 lit_backdrop(sampler2D backdrop, vec2 uv) {
	vec4 background = texture(backdrop, uv);
	vec4 light = texture(sunbeams, uv);
	return vec4(mix(background.rgb, light.rgb, light.a * sunlight_opacity), background.a);
}

void fragment() {
	if (bridge_position.y < deck_top) {
		vec2 sky_uv = UV + vec2(sky_offset * TEXTURE_PIXEL_SIZE.x, 0.0);
		COLOR = tint * lit_backdrop(TEXTURE, sky_uv);
	} else if (bridge_position.y >= 340.0) {
		// Sample the sky under the arch within its clear span. Ease the offset out
		// toward the stone edges so the underside stays fixed to the bridge deck.
		float arch_clearance = min(bridge_position.x - 200.0, 640.0 - bridge_position.x);
		float opening = smoothstep(0.0, 96.0, arch_clearance);
		vec2 arch_uv = UV + vec2(round(opening * sky_offset) * TEXTURE_PIXEL_SIZE.x, 0.0);
		COLOR = tint * lit_backdrop(TEXTURE, arch_uv);
	} else {
		vec2 deck_uv = vec2(UV.x, (bridge_position.y - ground_strip_top) / float(textureSize(deck, 0).y));
		COLOR = tint * texture(deck, deck_uv);
	}
}
