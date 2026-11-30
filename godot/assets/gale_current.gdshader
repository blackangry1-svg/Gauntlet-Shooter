shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void fragment() {
	float dash = fract(UV.x * 7.0 - TIME * 0.9);
	if (dash > 0.56) {
		discard;
	}
	ALBEDO = mix(vec3(0.31, 0.66, 0.76), vec3(0.78, 0.96, 1.0), smoothstep(0.18, 0.51, dash));
}
