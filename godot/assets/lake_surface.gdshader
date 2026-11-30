shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec2 half_span = vec2(13.5, 22.5);
varying vec2 surface_position;

void vertex() {
	surface_position = VERTEX.xz;
}

void fragment() {
	vec2 p = surface_position;
	float ripple = sin(p.y * 2.3 + p.x * 0.35 + 1.9 * sin(p.x * 0.42 + TIME * 0.33) + TIME * 0.63);
	float swell = sin(p.x * 0.56 - p.y * 0.27 - TIME * 0.27);
	vec2 margin = half_span - abs(p);
	float shore = 1.0 - smoothstep(0.0, 0.65, min(margin.x, margin.y));
	float crest = smoothstep(0.89, 0.995, ripple) * smoothstep(-0.3, 0.9, swell);
	ALBEDO = mix(vec3(0.055, 0.20, 0.24), vec3(0.13, 0.37, 0.40), 0.5 + 0.5 * swell);
	ALBEDO += vec3(0.11, 0.17, 0.16) * (crest + shore * 0.65);
}
