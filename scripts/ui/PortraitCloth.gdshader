shader_type canvas_item;
// The painted portrait has more reds than the four indexed animation swatches.
void fragment() {
    vec4 p = texture(TEXTURE,UV);
    float cloth = smoothstep(0.09,0.20,p.r-p.g)*smoothstep(-0.018,0.046,p.b-p.g);
    vec3 dye = vec3(p.g*.54,p.r*.96,p.r*1.12);
    COLOR = vec4(mix(p.rgb,dye,cloth),p.a);
}
