shader_type canvas_item;
render_mode unshaded;

uniform vec2 threshold = vec2(0.5);
uniform float aspect = 1.777778;
uniform vec4 shade : source_color = vec4(0.055, 0.067, 0.086, 1.0);
uniform float progress = 0.0;
uniform vec2 wipe = vec2(0.0);
uniform vec3 fog_tint : source_color;

float noise2(vec2 p) {
    vec3 q = fract(p.xyx*vec3(.118,.156,.103));
    q += dot(q,q.yzx + 23.41);
    return fract((q.x+q.y)*q.z);
}

float cloud(vec2 p) {
    vec2 u = smoothstep(vec2(0.),vec2(1.),fract(p));
    vec2 q = floor(p);
    return mix(mix(noise2(q),noise2(q+vec2(1.,0.)),u.x),
               mix(noise2(q+vec2(0.,1.)),noise2(q+1.),u.x),u.y);
}

void fragment() {
	// Close around the doorway and open around the arrival point.
	vec2 scale = vec2(aspect * 0.76, 1.0);
	float far_corner = length(max(threshold, 1.0 - threshold) * scale);
	float radius = mix(far_corner + 0.31, -0.31, progress);
	float distance_to_door = length((UV - threshold) * scale);
	// Both sides of a transfer converge on the same dark frame.
	float iris = smoothstep(radius - 0.30, radius + 0.30, distance_to_door);
	vec3 night = mix(shade.rgb, vec3(0.045, 0.047, 0.075), smoothstep(0.48, 0.94, progress));
	float opacity = mix(iris, smoothstep(0.0, 1.0, progress), 0.36);
	if (dot(wipe, wipe) > 0.5) {
		float along = dot(UV - 0.5, wipe) + 0.5;
		float edge = mix(-0.14, 1.14, progress);
		opacity = 1.0 - smoothstep(edge - 0.14, edge + 0.14, along);
		if (abs(wipe.y)>.5) {
			// At progress 1 both scenes sample the same fully opaque mist.
			// Reverse the wipe on arrival but keep both banks of fog rising.
			float travel = (progress-1.)*wipe.y;
			vec2 p = floor(UV*vec2(640.,360.)*.5)/vec2(320.,180.);
			vec2 q = p*vec2(4.,8.)+vec2(-.31,2.1)*travel;
			float vapor = .58*cloud(q)+.27*cloud(q*2.3)+.15*cloud(q*5.);
			float front = along-mix(-.49,1.49,progress)+(vapor-.5)*.31*wipe.y;
			opacity = mix(1.-smoothstep(-.32,.32,front),smoothstep(0.,1.,progress),.28);
			float lit = smoothstep(.21,.81,vapor);
			night = vec3(.031,.05,.105)+fog_tint*(.065+.35*lit);
			night += fog_tint*.25*(1.-smoothstep(0.,.25,abs(front)));
			vec2 fleck = p*vec2(37.,19.)+vec2(.36,4.9)*travel;
			float stars = step(.89,noise2(floor(fleck)))*step(length(fract(fleck)-.5),.092);
			night += stars*vec3(.84,.68,.42);
		}
	}
	COLOR = vec4(night, opacity);
}
