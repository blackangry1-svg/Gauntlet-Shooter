shader_type spatial;
render_mode unshaded;

varying vec2 molten_position;

void vertex() {
	molten_position = VERTEX.xz;
}

void fragment() {
	vec2 p = molten_position * 0.30;
	// Two slow folds break the crust into long plates. The only animation runs on the GPU.
	vec2 folded = p + vec2(sin(p.y * 1.36 + TIME * 0.09), sin(p.x * 1.08 - TIME * 0.065)) * 0.72;
	float seam_a = abs(sin(folded.x * 1.9 + folded.y * 0.72));
	float seam_b = abs(sin(folded.y * 2.04 - folded.x * 0.58 + 0.55 * sin(folded.x * 1.36)));
	float ridge = min(seam_a, seam_b);
	float flow = 1.0 - smoothstep(0.20, 0.78, ridge);
	float core = 1.0 - smoothstep(0.015, 0.20, ridge);
	float heat = 0.5 + 0.5 * sin(folded.y * 1.57 + folded.x * 0.91 + TIME * 0.13);
	vec3 crust = mix(vec3(0.19, 0.035, 0.012), vec3(0.64, 0.11, 0.018), heat);
	ALBEDO = mix(mix(crust, vec3(1.0, 0.35, 0.028), flow), vec3(1.0, 0.76, 0.20), core);
}
