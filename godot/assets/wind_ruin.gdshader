shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform bool wall = false;
uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 location;
varying vec3 face;
float tile_hash(vec2 key) {
	return fract(sin(dot(key, vec2(127.1, 311.7))) * 4375.5453);
}
void vertex() {
	location = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 p = location.xz;
	if (wall && abs(face.y) < 0.5) {
		p = vec2(abs(face.x) > 0.5 ? location.z : location.x, location.y);
	}
	vec2 span = wall ? vec2(2.8, 1.06) : vec2(2.55, 1.76);
	vec2 t = p / span;
	t.x += 0.5 * mod(floor(t.y), 2.0);
	vec2 cell = floor(t);
	vec2 tile = fract(t);
	vec2 edge = min(tile, 1.0 - tile) * span;
	float d = min(edge.x, edge.y);
	float v = tile_hash(cell);
	float lichen = sin(p.x * 0.75 + sin(p.y * 0.57)) * sin(p.y * 0.61 + p.x * 0.18) * 0.025;
	vec3 face_color = mix(vec3(0.20, 0.275, 0.30), vec3(0.42, 0.46, 0.45), v * 0.58 + 0.17) + lichen;
	if (wall) {
		face_color *= 0.77 + 0.12 * abs(face.z);
	}
	float aa = clamp(fwidth(d), 0.008, 0.18);
	float grout = smoothstep(0.018 - aa, 0.047 + aa, d);
	float rim = (1.0 - smoothstep(0.045, 0.12 + aa, d)) * grout;
	float veins = texture(rock, p * vec2(0.23,0.27)).g;
	face_color *= vec3(1.24,1.28,1.36)*(0.80+veins*1.31);
	ALBEDO = mix(face_color * 0.55, face_color, grout) + vec3(0.064) * rim;
}
