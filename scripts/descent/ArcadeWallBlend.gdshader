shader_type canvas_item;
render_mode unshaded;

const float PILLAR_RIGHT = 27.0;
const float PAINTED_FLOOR_START = 311.0;
const float PAINTED_FLOOR_SLOPE = 0.34;
const float WALL_LIFT_AT_FLOOR = 0.23;

varying vec4 sprite_tint;

void vertex() {
	sprite_tint = COLOR;
}

void fragment() {
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	float wall_run = max(pixel.x - PILLAR_RIGHT, 0.0);
	float painted_floor = PAINTED_FLOOR_START + pixel.x * PAINTED_FLOOR_SLOPE;
	float floor_y = painted_floor - wall_run * WALL_LIFT_AT_FLOOR;
	float height = 1.0 / TEXTURE_PIXEL_SIZE.y;
	vec2 sample_pixel = pixel;
	if (pixel.y < floor_y) {
		// The painted frieze and skirting slope more than the masonry between them.
		float frieze = 1.0 - smoothstep(45.0, 80.0, pixel.y);
		float lower_wall = max(pixel.y - 105.0, 0.0) / (floor_y - 105.0);
		float lift = mix(0.06, WALL_LIFT_AT_FLOOR, lower_wall * lower_wall) + 0.045 * frieze;
		sample_pixel.y += wall_run * lift;
	} else {
		// Pull paving from further into the aisle as more floor comes into view.
		float depth = (pixel.y - floor_y) / (height - floor_y);
		sample_pixel.x -= wall_run * 0.40 * depth;
		float sample_floor = PAINTED_FLOOR_START + sample_pixel.x * PAINTED_FLOOR_SLOPE;
		sample_pixel.y = mix(sample_floor, height, depth);
	}
	// Blend between the two source rows to keep shallow mortar lines continuous.
	vec2 row = vec2(sample_pixel.x, floor(sample_pixel.y - 0.5) + 0.5);
	vec4 upper = texture(TEXTURE, row * TEXTURE_PIXEL_SIZE);
	vec4 lower = texture(TEXTURE, (row + vec2(0.0, 1.0)) * TEXTURE_PIXEL_SIZE);
	COLOR = mix(upper, lower, fract(sample_pixel.y - 0.5)) * sprite_tint;

	// Keep the plinth opaque while blending its painted floor into the aisle tiles.
	float below_plinth = smoothstep(-4.0, 4.0,
		sample_pixel.y - PAINTED_FLOOR_START - sample_pixel.x * PAINTED_FLOOR_SLOPE);
	float floor_overlap = smoothstep(0.0, 42.0, pixel.x);
	COLOR.a *= mix(1.0, floor_overlap, below_plinth);
}
