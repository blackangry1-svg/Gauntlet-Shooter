shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	vec2 q = UV*2.0-1.0;
	ALBEDO = vec3(0.019,0.012,0.036);
	ALPHA = 0.72 * (1.0-smoothstep(0.08,1.0,dot(q,q)));
}
