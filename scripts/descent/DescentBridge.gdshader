shader_type canvas_item;
render_mode unshaded;

uniform sampler2D deck : filter_nearest, repeat_disable;
uniform float deck_top;
uniform float ground_strip_top;
uniform float sky_offset;

varying vec2 bridge_position;
varying vec4 tint;

void vertex() {
	bridge_position = VERTEX;
	tint = COLOR;
}

void fragment() {
	if (bridge_position.y < deck_top) {
		COLOR = tint * texture(TEXTURE, UV + vec2(sky_offset * TEXTURE_PIXEL_SIZE.x, 0.0));
	} else {
		// Sample the sky under the arch within its clear span. Ease the offset out
		// toward the stone edges so the underside stays fixed to the bridge deck.
		float arch_clearance = min(bridge_position.x - 200.0, 640.0 - bridge_position.x);
		float opening = smoothstep(0.0, 96.0, arch_clearance) * step(340.0, bridge_position.y);
		vec2 deck_uv = vec2(UV.x + round(opening * sky_offset) * TEXTURE_PIXEL_SIZE.x,
			(bridge_position.y - ground_strip_top) / float(textureSize(deck, 0).y));
		COLOR = tint * texture(deck, deck_uv);
	}
}
