shader_type canvas_item;
render_mode unshaded;

uniform sampler2D stage_backdrop : source_color, filter_linear, repeat_disable;
uniform float open_amount : hint_range(0.0, 1.0) = 0.0;
uniform float time = 0.0;

// Bounds and silhouettes are in theatre_hall.png pixels.
const vec2 CURTAIN_X = vec2(102.0, 444.0);
const vec2 CURTAIN_Y = vec2(34.0, 231.0);
const float CENTRE = (CURTAIN_X.x + CURTAIN_X.y) * 0.5;

bool gold_thread(vec3 paint) {
	return paint.r > 0.12 && paint.g > paint.r * 0.38 && paint.g > paint.b * 1.20;
}

bool fixed_trim(vec2 p, vec3 paint) {
	// The three hanging swags and their tie cords stay on the proscenium.
	vec2 swag = vec2(168.0, 56.0);
	float bottom = 92.0;
	if (p.x >= 224.0 && p.x < 368.0) {
		swag = vec2(296.0, 72.0);
		bottom = 96.0;
	} else if (p.x >= 368.0) {
		swag.x = 424.0;
	}
	float across = (p.x - swag.x) / swag.y;
	float hem = mix(bottom, 43.0, across * across);
	// The arch comes down over the far left edge of the painted cloth.
	hem = max(hem, 60.0 - 1.9 * (p.x - CURTAIN_X.x));
	if (p.y < hem - 10.0 || (p.y < hem + 5.0 && gold_thread(paint))) {
		return true;
	}
	float cord = min(abs(p.x - 112.5), min(abs(p.x - 223.5), abs(p.x - 368.0)));
	return p.y < 100.0 && cord < 6.0 && gold_thread(paint);
}

bool chair_covers(vec2 p) {
	if (p.y < 199.0) {
		return false;
	}
	// Width at each row of the repeated chairs, from the crown to the armrests.
	const vec2 CHAIR_ROWS[32] = {
		vec2(-1, 1), vec2(-2, 2), vec2(-4, 3), vec2(-5, 6),
		vec2(-6, 7), vec2(-8, 8), vec2(-9, 9), vec2(-12, 12),
		vec2(-12, 12), vec2(-12, 12), vec2(-13, 14), vec2(-13, 14),
		vec2(-13, 14), vec2(-13, 13), vec2(-13, 13), vec2(-13, 13),
		vec2(-12, 13), vec2(-12, 13), vec2(-12, 13), vec2(-15, 16),
		vec2(-16, 17), vec2(-16, 17), vec2(-16, 18), vec2(-16, 18),
		vec2(-17, 18), vec2(-18, 18), vec2(-19, 18), vec2(-19, 18),
		vec2(-19, 18), vec2(-19, 18), vec2(-19, 18), vec2(-18, 17)
	};
	float centre = p.x < 282.0 ? 257.0 : (p.x < 333.0 ? 308.0 : 359.0);
	vec2 edges = CHAIR_ROWS[int(clamp(p.y - 199.0, 0.0, 31.0))] + centre;
	return p.x >= edges.x && p.x <= edges.y;
}

vec3 stage_paint(vec2 p) {
	vec2 at = (p - vec2(CURTAIN_X.x, CURTAIN_Y.x)) /
		vec2(CURTAIN_X.y - CURTAIN_X.x, CURTAIN_Y.y - CURTAIN_Y.x);
	// The repainted backdrop is one low-key, plague-stained skyline. It replaces
	// the festive blue brochure city from the old vaulted-interiors sheet.
	vec2 backdrop_uv = clamp(at, vec2(0.002), vec2(0.998));
	float wings = 1.0 - smoothstep(0.27, 0.55, abs(at.x - 0.5));
	float overhead_shadow = smoothstep(0.12, 0.44, at.y);
	vec3 lit = texture(stage_backdrop, backdrop_uv).rgb * mix(0.24, 0.95, wings * overhead_shadow);
	// Low, creeping mist that drifts a little more on one side of the stage.
	float veil = smoothstep(0.54, 0.98, at.y) * (0.10 + 0.045 * sin(time * 0.37 + at.x * 7.0));
	lit = mix(lit, vec3(0.25, 0.29, 0.34), veil);
	return mix(lit, vec3(0.075, 0.028, 0.023), smoothstep(0.96, 1.0, at.y) * 0.86);
}

vec2 cloth_sample(vec2 p, float edge, float along) {
	vec2 sample_at = vec2(mix(edge, CENTRE, along), p.y);
	// Use the same cloth folds under the trim and behind the chair cutouts.
	if (sample_at.y < 102.0) {
		sample_at.y = 203.0 - sample_at.y;
	} else if (chair_covers(sample_at)) {
		if (sample_at.y < 213.0) {
			sample_at.y = 398.0 - sample_at.y;
		} else {
			sample_at.x -= 155.0;
			if (sample_at.x < CURTAIN_X.x) {
				sample_at.x += 73.0;
			}
		}
	}
	return floor(sample_at) + 0.5;
}

void fragment() {
	vec2 p = floor(UV / TEXTURE_PIXEL_SIZE);
	vec4 hall = texture(TEXTURE, UV);
	COLOR = hall;
	// Extend the apron floor over the painted stage riser, following the planks toward the back.
	if (p.x >= 80.0 && p.x < 526.0 && p.y >= 245.0 && p.y < 277.0) {
		float depth = 277.0 - p.y;
		float plank_x = clamp(320.0 + (p.x - 320.0) * (1.0 + depth * 0.0025), 81.0, 524.0);
		vec2 plank = vec2(floor(plank_x) + 0.5, 277.5 + min(8.0, floor(depth * 0.25)));
		vec3 wood = texture(TEXTURE, plank * TEXTURE_PIXEL_SIZE).rgb;
		COLOR.rgb = wood * mix(vec3(1.0), vec3(1.30, 1.12, 0.95), depth / 32.0);
	}
	if (open_amount > 0.0 && p.x >= CURTAIN_X.x && p.x < CURTAIN_X.y &&
			p.y >= CURTAIN_Y.x && p.y < CURTAIN_Y.y && !fixed_trim(p, hall.rgb) && !chair_covers(p)) {
		float edge = p.x < CENTRE ? CURTAIN_X.x : CURTAIN_X.y;
		float reach = mix(CENTRE - CURTAIN_X.x, 37.0 + 7.0 * sin(p.y * 0.022), open_amount);
		vec3 art = stage_paint(p);
		float along = abs(p.x - edge) / reach;
		if (along < 1.0) {
			float fold = 0.91 + 0.09 * cos(along * 55.0 + p.y * 0.013);
			vec2 fabric_uv = cloth_sample(p, edge, along) * TEXTURE_PIXEL_SIZE;
			art = texture(TEXTURE, fabric_uv).rgb * mix(1.0, fold, open_amount);
		}
		COLOR.rgb = mix(hall.rgb, art, smoothstep(0.0, 0.035, open_amount));
	}
	// Eerie house grade: drain the festive warmth, sink the whole hall a stop
	// lower, then pull the edges into a cold vignette. Bright gold survives a
	// little as tarnished brass so interaction markers remain readable.
	vec3 c = COLOR.rgb;
	float l = dot(c, vec3(0.24, 0.62, 0.14));
	c = mix(c, vec3(l) * vec3(0.72, 0.84, 1.04), 0.32);
	c *= 0.72;
	vec2 q = (p / vec2(640.0, 360.0) - 0.5) * vec2(1.0, 1.18);
	float vig = smoothstep(0.30, 0.77, length(q));
	c *= 1.0 - 0.52 * vig;
	// The edges of the proscenium breathe in and out of the dark.
	c *= 0.965 + 0.035 * sin(time * 0.83 + p.x * 0.021 + p.y * 0.013);
	COLOR.rgb = c;
}
