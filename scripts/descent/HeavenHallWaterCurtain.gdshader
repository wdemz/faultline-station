shader_type canvas_item;
render_mode unshaded;

uniform sampler2D backdrop : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D pilgrim_sheet : filter_nearest, repeat_disable;
uniform sampler2D front_pier : filter_nearest, repeat_disable;
uniform vec2 front_pier_origin;
uniform vec2 curtain_size;
uniform float flow_time;
uniform vec2 frame_size;
uniform vec2 frame_origin;
uniform vec2 reflection_center;
uniform vec2 reflection_scale = vec2(1.0);
uniform vec4 reflection_tint : source_color = vec4(1.0);
uniform float reflection_strength;
uniform vec2 sword_origin;
uniform vec2 sword_extent = vec2(48.0, 13.0);
uniform float sword_phase = 1.0;
uniform vec4 upper_tread; // Left, right, front lip and riser height.
uniform vec4 lower_tread;
uniform float floor_y;
uniform vec3 foot_contact;

// Shaft center, shaft radius, and the sole of each pier in the hall painting.
const vec3 painted_piers[3] = vec3[3](
	vec3(233.0, 16.0, 245.0), vec3(404.0, 17.0, 246.0), vec3(569.0, 17.0, 245.0));

float hash(float n) {
	return fract(sin(n * 127.1 + 74.7) * 43758.5453);
}

float front_pier_coverage(vec2 p) {
	vec2 uv = (p - front_pier_origin + 0.5) / vec2(textureSize(front_pier, 0));
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThanEqual(uv, vec2(1.0)))) {
		return 0.0;
	}
	return texture(front_pier, uv).a;
}

float pier_base_wake(vec2 p, vec3 pier, float base_radius) {
	vec2 at = p - vec2(pier.x, pier.z - 5.0);
	if (at.y < -5.0 || at.y > 18.0) {
		return 0.0;
	}
	float rim = length(at / vec2(base_radius + 4.0, 7.0));
	float along_edge = 1.0 - smoothstep(0.06, 0.25, abs(rim - 1.0));
	float phase = fract(flow_time * 1.45 + pier.x * 0.08);
	float outward = 1.0 - smoothstep(0.055, 0.15, abs(rim - mix(1.13, 1.75, phase)));
	float broken_foam = mix(0.27, 1.0, step(0.48, hash(floor(p.x / 3.0) + floor(flow_time * 6.0))));
	float front_arc = smoothstep(-3.0, 4.0, at.y);
	float side_flow = abs(abs(at.x) - base_radius - max(0.0, at.y - 4.0) * 0.51);
	float runoff = (1.0 - smoothstep(0.5, 3.5, side_flow)) * (1.0 - smoothstep(4.0, 15.0, at.y));
	return front_arc * broken_foam * (along_edge * 0.78 + outward * (1.0 - phase) * 0.52 + runoff * 0.49);
}

vec4 water_on_pier(vec2 p, vec2 screen_uv, vec2 pixel, vec3 pier, float radius, float coverage) {
	vec2 at = vec2(p.x - pier.x, p.y);
	float side = clamp(at.x / radius, -1.0, 1.0);
	float angle = asin(side);
	float width = sqrt(max(0.0, 1.0 - side * side));
	float seed = pier.x * 0.073;
	float down = p.y - floor(flow_time * 40.0);

	// Cylindrical coordinates bring the falling threads closer together at the sides.
	float column = (angle + 1.6) * radius;
	float bead_seed = hash(floor(column / 4.0) + pier.x);
	float thread = step(mod(column + floor(p.y * 0.035), 4.0), 1.0) *
		step(0.37, bead_seed) * step(0.32, fract(down / (20.0 + 35.0 * bead_seed) + bead_seed));
	float coil = 0.5 + 0.5 * sin(angle * 2.7 + p.y * 0.077 - flow_time * 3.35 + seed);
	float band = smoothstep(0.62, 0.95, coil) * (0.35 + 0.65 * width);
	float crest = smoothstep(0.94, 0.995, coil);
	float flank = smoothstep(0.71, 0.94, abs(side)) * (1.0 - smoothstep(0.96, 1.0, abs(side)));
	float edge_beads = flank * (0.3 + 0.7 * step(0.27, fract(down / 31.0 + side + seed)));

	vec2 bend = round(vec2(side * 2.0 + (coil - 0.5) * 1.7, 1.6 * sin(p.y * 0.19 - flow_time * 3.4)));
	vec3 stone = texture(backdrop, screen_uv + bend * pixel).rgb;
	vec3 glaze = mix(stone * vec3(0.62, 0.94, 1.10), vec3(0.06, 0.49, 0.62), 0.19 + 0.22 * band);
	float glint = 0.46 * crest + 0.27 * thread + 0.66 * edge_beads;
	vec3 film = mix(glaze, vec3(0.57, 0.92, 0.98), min(0.86, glint));
	return vec4(film, coverage * (0.35 + 0.27 * band + 0.20 * edge_beads));
}

vec4 over(vec4 surface, vec4 under) {
	float under_alpha = under.a * (1.0 - surface.a);
	float alpha = surface.a + under_alpha;
	return vec4((surface.rgb * surface.a + under.rgb * under_alpha) / max(0.001, alpha), alpha);
}

vec4 wrapped_pier(vec2 p, vec2 screen_uv, vec2 pixel, vec3 pier, float front_mask, bool is_front) {
	float base_radius = pier.y + (is_front ? 22.0 : 10.0);
	float base_flare = is_front
		? 8.0 * smoothstep(pier.z - 111.0, pier.z - 88.0, p.y) + 14.0 * smoothstep(pier.z - 37.0, pier.z - 8.0, p.y)
		: 7.0 * smoothstep(pier.z - 60.0, pier.z - 43.0, p.y) + 3.0 * smoothstep(pier.z - 16.0, pier.z - 5.0, p.y);
	float capital = (is_front ? 4.0 : 9.0) * (1.0 - smoothstep(25.0, 53.0, p.y));
	float radius = pier.y + base_flare + capital;
	float contour = (1.0 - smoothstep(radius - 1.0, radius + 1.0, abs(p.x - pier.x))) *
		(1.0 - smoothstep(pier.z - 1.0, pier.z + 1.0, p.y));
	float coverage = is_front ? front_mask : contour;
	vec4 film = vec4(0.0);
	if (coverage > 0.0) {
		film = water_on_pier(p, screen_uv, pixel, pier, radius, coverage);
	}
	// A thin sheet sits just outside the stone silhouette where water rounds the sides.
	float shell = (1.0 - smoothstep(radius + 1.0, radius + 3.0, abs(p.x - pier.x))) *
		(1.0 - smoothstep(pier.z - 1.0, pier.z + 1.0, p.y));
	if (is_front) {
		shell = max(front_pier_coverage(p + vec2(3.0, 0.0)), front_pier_coverage(p - vec2(3.0, 0.0)));
	}
	float fringe = max(0.0, shell - coverage);
	float fringe_phase = fract((p.y - floor(flow_time * 51.0)) / 32.0 + pier.x * 0.19);
	float fringe_alpha = fringe * (0.17 + 0.35 * step(0.28, fringe_phase));
	film = over(film, vec4(0.37, 0.82, 0.92, fringe_alpha));
	float wake = pier_base_wake(p, pier, base_radius) * (1.0 - coverage * 0.75);
	return over(vec4(0.58, 0.88, 0.92, wake), film);
}

vec4 pier_water(vec2 p, vec2 screen_uv, vec2 pixel, float front_mask) {
	if (p.x < 122.0) {
		return wrapped_pier(p, screen_uv, pixel, vec3(40.0, 31.0, floor_y - 2.0), front_mask, true);
	}
	for (int index = 0; index < 3; index++) {
		vec3 pier = painted_piers[index];
		if (abs(p.x - pier.x) < 54.0 && p.y < pier.z + 18.0) {
			return wrapped_pier(p, screen_uv, pixel, pier, 0.0, false);
		}
	}
	return vec4(0.0);
}

vec3 refracted_backdrop(vec2 uv, vec2 pixel, vec2 bend) {
	vec2 at = uv + bend * pixel;
	vec3 blur = texture(backdrop, at).rgb * 4.0;
	blur += texture(backdrop, at + vec2(3.5, 0.0) * pixel).rgb * 2.0;
	blur += texture(backdrop, at - vec2(3.5, 0.0) * pixel).rgb * 2.0;
	blur += texture(backdrop, at + vec2(0.0, 4.5) * pixel).rgb * 2.0;
	blur += texture(backdrop, at - vec2(0.0, 4.5) * pixel).rgb * 2.0;
	blur += texture(backdrop, at + vec2(3.5, 3.5) * pixel).rgb;
	blur += texture(backdrop, at + vec2(-3.5, 3.5) * pixel).rgb;
	blur += texture(backdrop, at + vec2(3.5, -3.5) * pixel).rgb;
	blur += texture(backdrop, at - vec2(3.5, 3.5) * pixel).rgb;
	return blur / 16.0;
}

vec4 pilgrim_pixel(vec2 at, vec2 sheet_size) {
	if (any(lessThan(at, vec2(0.0))) || any(greaterThanEqual(at, frame_size))) {
		return vec4(0.0);
	}
	vec4 ink = texture(pilgrim_sheet, (frame_origin + floor(at) + 0.5) / sheet_size);
	return vec4(ink.rgb * ink.a, ink.a);
}

vec4 reflected_pilgrim(vec2 p, vec2 bend) {
	vec2 at = (p - reflection_center + bend * vec2(0.9, 0.45)) / reflection_scale + frame_size * 0.5;
	if (reflection_strength <= 0.0 || any(lessThan(at, vec2(-3.0))) ||
			any(greaterThan(at, frame_size + 3.0))) {
		return vec4(0.0);
	}
	vec2 sheet_size = vec2(textureSize(pilgrim_sheet, 0));
	vec4 ink = pilgrim_pixel(at, sheet_size) * 3.0;
	ink += pilgrim_pixel(at + vec2(2.0, 0.0), sheet_size);
	ink += pilgrim_pixel(at - vec2(2.0, 0.0), sheet_size);
	ink += pilgrim_pixel(at + vec2(0.0, 2.0), sheet_size);
	ink += pilgrim_pixel(at - vec2(0.0, 2.0), sheet_size);
	vec3 pigment = ink.rgb / max(ink.a, 0.001) * reflection_tint.rgb;
	vec3 wet_pigment = mix(vec3(0.06, 0.22, 0.31), pigment * vec3(0.83, 1.02, 1.14), 0.73);
	return vec4(wet_pigment, (ink.a / 7.0) * reflection_strength * reflection_tint.a);
}

float reflected_slash(vec2 p, vec2 bend) {
	if (sword_phase >= 1.0 || reflection_strength <= 0.0) {
		return 0.0;
	}
	vec2 sword = (p + bend * 0.7 - sword_origin) / sword_extent;
	sword.x *= sign(reflection_scale.x);
	if (sword.x < 0.0 || abs(sword.y) > 1.5) {
		return 0.0;
	}
	float radius = length(sword);
	float tip = mix(-1.18, 1.15, smoothstep(0.0, 0.67, sword_phase));
	float sweep = tip - atan(sword.y, max(0.001, sword.x));
	float rim = 1.0 - smoothstep(0.025, 0.19, abs(radius - 0.81));
	return rim * smoothstep(-0.17, 0.04, sweep) * (1.0 - smoothstep(0.55, 1.13, sweep)) *
		(1.0 - smoothstep(0.52, 0.98, sword_phase)) * reflection_strength;
}

vec4 water_curtain(vec2 p, vec2 screen_uv, vec2 pixel) {
	float edge_shift = floor(3.0 * sin(p.y * 0.052) + 2.0 * sin(p.y * 0.116 - flow_time * 2.1));
	float margin = min(p.x - 4.0 + edge_shift, curtain_size.x - p.x - 6.0 - edge_shift);
	float lip = upper_tread.z - 1.0 + floor(2.5 * sin(p.x * 0.047) + 1.5 * sin(p.x * 0.13 + flow_time * 3.2));
	float height_above_pool = lip - p.y;
	float edge = smoothstep(-1.0, 17.0, margin);
	float sheet = edge * smoothstep(-7.0, 11.0, height_above_pool);
	if (sheet <= 0.0) {
		return vec4(0.0);
	}

	vec2 bend = round(vec2(
		2.1 * sin(p.y * 0.054 - flow_time * 3.9 + p.x * 0.026) +
		0.55 * sin(p.y * 0.19 - flow_time * 6.1),
		0.9 * sin(p.x * 0.061 + p.y * 0.022 - flow_time * 3.1)));
	vec3 behind = refracted_backdrop(screen_uv, pixel, bend);
	float x = p.x + floor(bend.x * 0.55);
	float folds = 0.5 + 0.5 * sin(x * 0.084 + sin(p.y * 0.019 - flow_time * 1.35) * 0.88);
	folds = floor(folds * 5.0) * 0.2;
	float light = smoothstep(0.28, 0.83, dot(behind, vec3(0.25, 0.56, 0.19)));
	float current = 0.5 + 0.5 * sin(x * 0.043 + sin(x * 0.017) * 2.4 + p.y * 0.007);
	vec3 water = mix(behind * vec3(0.76, 0.98, 1.10), vec3(0.10, 0.54, 0.67),
		0.09 + 0.16 * folds + 0.15 * current);

	// Offset the flow speed and phase independently across the falling strands.
	float lane = floor(x / 4.0);
	float seed = hash(lane);
	float falling = fract((p.y - floor(flow_time * (46.0 + seed * 48.0))) / (36.0 + 53.0 * seed) + seed * 7.0);
	float thread = step(0.63, seed) * step(mod(x + floor(seed * 3.0), 4.0), floor(seed * 2.0) - 1.0);
	thread *= step(0.48, falling) * (1.0 - step(0.92, falling));
	float bead = thread * step(0.48, falling) * (1.0 - step(0.52, falling));
	float ribbon = step(0.79, folds) * (0.3 + 0.7 * step(0.31, fract(p.y / 86.0 - flow_time * 0.9 + seed * 0.4)));

	vec4 reflection = reflected_pilgrim(p, bend);
	water = mix(water, reflection.rgb, reflection.a * (1.0 - 0.24 * thread));
	water = mix(water, vec3(0.84, 1.0, 0.93), reflected_slash(p, bend) * (1.0 - 0.24 * thread));
	vec3 glint = mix(vec3(0.36, 0.83, 0.91), vec3(0.83, 0.96, 0.91), light);
	water = mix(water, glint, 0.27 * thread + 0.24 * bead + 0.15 * ribbon * current);

	float crest = step(0.59, hash(floor(x / 5.0) + floor(flow_time * 3.0)));
	crest *= 1.0 - step(2.0, abs(height_above_pool));
	float spray = step(0.81, hash(floor(p.x / 2.0) + 13.0 * floor(p.y / 2.0) + floor(flow_time * 9.0)));
	spray *= (1.0 - smoothstep(3.0, 17.0, height_above_pool)) * step(1.0, height_above_pool);
	water = mix(water, glint, 0.76 * crest + 0.5 * spray);
	return vec4(water, min(1.0, sheet * 0.94 + edge * (0.36 * crest + 0.19 * spray)));
}

float tread_span(float x, vec4 tread) {
	return smoothstep(0.0, 15.0, min(x - tread.x, tread.y - x));
}

float riser_band(float y, vec4 tread) {
	float depth = y - tread.z;
	return smoothstep(-1.0, 1.0, depth) * (1.0 - smoothstep(tread.w - 3.0, tread.w + 1.0, depth));
}

float boot_ripple(vec2 p) {
	vec2 from_boot = p - foot_contact.xy;
	float phase = fract(flow_time * 1.85);
	float radius = length(from_boot * vec2(1.0, 2.9));
	float ring = 1.0 - smoothstep(0.45, 1.25, abs(radius - mix(4.0, 15.0, phase)));
	float at_sole = 1.0 - smoothstep(0.4, 1.4, abs(radius - 4.0));
	float arc = smoothstep(-2.0, 1.0, from_boot.y);
	float breakup = 0.4 + 0.6 * step(0.35, hash(floor(from_boot.x / 2.0) + floor(flow_time * 4.0)));
	return (ring * (1.0 - 0.7 * phase) + 0.36 * at_sole) * arc * breakup * foot_contact.z;
}

vec4 stair_water(vec2 p, vec2 screen_uv, vec2 pixel, float front_mask) {
	if (p.y < upper_tread.z - 9.0) {
		return vec4(0.0);
	}

	float floor_blend = smoothstep(lower_tread.z + lower_tread.w - 1.0, floor_y + 4.0, p.y);
	float upper_span = tread_span(p.x, upper_tread);
	float lower_span = tread_span(p.x, lower_tread);
	float stair_span = mix(upper_span, lower_span, smoothstep(upper_tread.z, lower_tread.z, p.y));
	float floor_span = smoothstep(2.0, 23.0, min(p.x, curtain_size.x - p.x));
	float spread = mix(stair_span, floor_span, floor_blend);
	spread *= 1.0 - front_mask;

	float stream_x = p.x + floor(3.0 * sin(p.y * 0.13 + p.x * 0.029) +
		floor_blend * 4.0 * sin(p.x * 0.045 + p.y * 0.065));
	float broad = 0.5 + 0.5 * sin(stream_x * 0.103 + sin(stream_x * 0.029) * 1.7);
	float narrow = 0.5 + 0.5 * sin(stream_x * 0.39);
	float channel = smoothstep(0.27, 0.89, 0.7 * broad + 0.3 * narrow);
	float shore = floor_y + 16.0 + 15.0 * channel + 3.0 * sin(stream_x * 0.073);
	float wet = spread * smoothstep(upper_tread.z - 9.0, upper_tread.z + 1.0, p.y);
	wet *= 1.0 - smoothstep(shore - 7.0, shore + 2.0, p.y);
	if (wet <= 0.0) {
		return vec4(0.0);
	}

	float upper_riser = riser_band(p.y, upper_tread) * upper_span;
	float lower_riser = riser_band(p.y, lower_tread) * lower_span;
	float riser = max(upper_riser, lower_riser);
	float travel = p.y - max(0.0, p.y - floor_y) * 0.37;
	float run = travel - floor(flow_time * 33.0);
	float stream_seed = hash(floor(stream_x / 3.0));
	float trickle = step(0.53, stream_seed) * step(mod(stream_x, 3.0), 1.0);
	trickle *= step(0.28, fract(run / 17.0 + stream_seed)) * (0.25 + 0.75 * channel);
	float lip_distance = min(abs(p.y - upper_tread.z), abs(p.y - lower_tread.z));
	float foam = (1.0 - smoothstep(0.0, 2.0, lip_distance)) *
		step(0.38, hash(floor(p.x / 5.0) + floor(flow_time * 4.0)));
	foam *= 0.21 + 0.79 * channel;
	float wave = fract((run + floor(3.0 * sin(stream_x * 0.055))) / 9.0);
	wave = step(wave, 0.15) * channel * step(0.4, hash(floor(stream_x / 7.0) + floor(run / 9.0)));
	float shore_glint = 1.0 - smoothstep(0.2, 1.4, abs(p.y - shore + 5.0));
	shore_glint *= channel * step(0.55, hash(floor(stream_x / 4.0) + floor(flow_time * 3.0)));
	float feet = boot_ripple(p);
	float glint = 0.62 * foam + 0.33 * wave + 0.49 * trickle * riser + 0.28 * shore_glint + 0.81 * feet;

	vec2 ripple = vec2(round(1.3 * sin(p.y * 0.63 - flow_time * 4.6)), 0.0);
	vec3 stone = texture(backdrop, screen_uv + ripple * pixel).rgb;
	vec3 wash = mix(stone * vec3(0.67, 0.96, 1.08), vec3(0.12, 0.49, 0.59), 0.21 + 0.24 * riser);
	vec3 water = mix(wash, vec3(0.66, 0.93, 0.96), min(0.9, glint));
	float coverage = 0.16 + 0.40 * channel + 0.19 * riser + 0.34 * glint;
	return vec4(water, wet * min(0.91, coverage));
}

void fragment() {
	vec2 p = floor(UV * curtain_size);
	float front_mask = p.x < 122.0 ? front_pier_coverage(p) : 0.0;
	vec4 curtain = water_curtain(p, SCREEN_UV, SCREEN_PIXEL_SIZE);
	vec4 runoff = stair_water(p, SCREEN_UV, SCREEN_PIXEL_SIZE, front_mask);
	vec4 wrapping = pier_water(p, SCREEN_UV, SCREEN_PIXEL_SIZE, front_mask);
	COLOR = over(wrapping, over(runoff, curtain));
}
