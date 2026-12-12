shader_type canvas_item;

uniform float lip_y;
varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	COLOR.a *= step(world_y, lip_y);
}
