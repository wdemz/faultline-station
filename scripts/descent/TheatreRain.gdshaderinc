uniform bool animated_rain = false;
uniform bool street_rain = false;
uniform sampler2D theatre_rain_mask : filter_linear, repeat_disable;
uniform float rain_time = 0.0;
uniform float rain_origin_x = 0.0;

float rain_random(float seed) {
	return fract(sin(seed * 127.1 + 11.7) * 43758.5453);
}

float falling_streak(vec2 pixel, float pitch, float layer_seed, float fall_speed,
		float min_length, float max_length) {
	float column = floor(pixel.x / pitch);
	float seed = column + layer_seed;
	float speed = fall_speed * mix(0.8, 1.2, rain_random(seed));
	float spacing = mix(42.0, 83.0, rain_random(seed + 19.0));
	float travel = pixel.y - rain_time * speed + rain_random(seed + 41.0) * spacing;
	float drop_seed = seed + floor(travel / spacing) * 101.0;
	float lane = floor(rain_random(drop_seed + 57.0) * pitch);
	float length = floor(mix(min_length, max_length, rain_random(drop_seed + 23.0)));
	float tail = floor(mod(travel, spacing));
	float head = smoothstep(0.0, length, tail) * (1.0 - step(length, tail));
	return head * step(abs(mod(pixel.x, pitch) - lane), 0.1) *
		mix(0.25, 1.0, rain_random(drop_seed + 71.0));
}

vec2 rain_coverage(vec2 uv, float y) {
	if (street_rain) {
		return vec2(1.0 - smoothstep(216.0, 260.0, y), 0.0);
	}
	vec2 mask = texture(theatre_rain_mask, uv).rg;
	mask.g *= 1.0 - smoothstep(190.0, 227.0, y);
	return mask;
}

vec3 rain_streak_color(vec2 pixel, vec2 mask) {
	float distant = falling_streak(pixel, 6.0, 17.0, 107.0, 5.0, 19.0);
	float near = falling_streak(pixel, 11.0, 150.0, 191.0, 10.0, 25.0);
	float rain = (0.50 * distant + 0.83 * near) * mask.r;
	rain += (0.36 * distant + 0.53 * near) * mask.g;
	return vec3(0.13, 0.69, 0.77) * rain;
}
