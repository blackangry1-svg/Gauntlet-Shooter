shader_type spatial;
render_mode unshaded, shadows_disabled;

void fragment() {
	float rim = pow(max(0.0, 1.0 - dot(NORMAL, VIEW)), 1.7);
	float lines = abs(sin(UV.x * 37.699)) * abs(sin(UV.y * 18.85));
	float wave = 0.5 + 0.5 * sin(TIME * 0.9 + UV.x * 18.85 + 2.4 * cos(UV.y * 9.425));
	vec3 body = mix(vec3(0.13,0.045,0.32), vec3(0.24,0.30,0.68), wave);
	body += vec3(0.38,0.40,0.65) * (1.0 - smoothstep(0.01,0.04,lines));
	ALBEDO = mix(body, vec3(0.84,0.94,1.0), rim);
}
