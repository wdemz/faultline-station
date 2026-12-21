shader_type canvas_item;

// The fire and jeweled clasp share a slow pulse. Preserve the warm silk.
void fragment() {
    vec4 p = texture(TEXTURE, UV);
    float flame = smoothstep(0.16, 0.52, min(p.g, p.b) - p.r);
    float pulse = 0.5 + 0.5*sin(TIME * 4.0 + UV.x * 18.0 - UV.y * 24.0);
    p.rgb += flame * pulse * vec3(0.32, 0.22, 0.16);
    COLOR = p;
}
