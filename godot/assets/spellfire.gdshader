shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.53, 0.12, 1.0);

void vertex() {
	// Screen-facing, depth-tested and centred on the swept collision point.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = abs(UV*2.0-1.0);
	float r = length(p);
	float feather = max(fwidth(r),0.01);
	float heart = 1.0-smoothstep(0.125,0.205+feather,r);
	float flare = max(0.0,1.0-r);
	float star = 1.0-smoothstep(0.02,0.12+feather, min(p.x,p.y)+max(p.x,p.y)*0.10);
	float rim = 1.0-smoothstep(0.012,0.033+feather,abs(r-0.326));
	float spark = max(heart,star*flare);
	ALBEDO = mix(tint.rgb,vec3(1.0,0.985,0.91),spark);
	ALPHA = clamp(spark + 0.51*rim + 0.78*flare*flare,0.0,1.0);
}
