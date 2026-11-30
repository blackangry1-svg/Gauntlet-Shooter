shader_type sky;

// Circular, static ridgelines meet at the panorama seam.
float peak(float index, float count) {
	return fract(sin(mod(index, count) * 61.71 + 4.17) * 15731.41);
}

float ridge(float u, float count) {
	float x = fract(u) * count;
	return mix(peak(floor(x), count), peak(floor(x) + 1.0, count), fract(x));
}

float cloud_seed(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1137, 0.0931, 0.1023));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Wrap the static cloud field around the whole skyline.
float cloud_field(float u, float v, float columns) {
	vec2 uv = vec2(u * columns, v);
	vec2 i = floor(uv);
	vec2 f = fract(uv);
	f *= f * (3.0 - 2.0 * f);
	float a = mod(i.x, columns);
	float b = mod(i.x + 1.0, columns);
	return mix(mix(cloud_seed(vec2(a, i.y)), cloud_seed(vec2(b, i.y)), f.x),
		mix(cloud_seed(vec2(a, i.y + 1.0)), cloud_seed(vec2(b, i.y + 1.0)), f.x), f.y);
}

void sky() {
	float u = SKY_COORDS.x;
	float h = EYEDIR.y;
	float west = smoothstep(-0.3, 0.95, dot(EYEDIR.xz, vec2(-0.92, -0.39)));
	vec3 horizon = mix(vec3(0.56, 0.69, 0.77), vec3(0.91, 0.74, 0.58), west);
	vec3 air = mix(horizon, vec3(0.19, 0.31, 0.49), smoothstep(-0.04, 0.76, h));
	float wisps = 0.68 * cloud_field(u + 0.22 * h, 16.0 * h + 3.0, 11.0)
		+ 0.32 * cloud_field(u + 0.18 * h, 40.0 * h + 5.8, 29.0);
	float bank = smoothstep(0.50, 0.76, wisps) * smoothstep(0.03, 0.19, h);
	vec3 vapor = mix(vec3(0.48, 0.57, 0.70), vec3(0.92, 0.85, 0.76), clamp(west * 0.55 + h * 0.30, 0.0, 1.0));
	air = mix(air, vapor, bank * 0.84);
	float far_line = 0.035 + 0.18 * ridge(u + 0.08, 27.0) + 0.046 * ridge(u, 83.0);
	float near_line = -0.095 + 0.16 * ridge(u + 0.15, 19.0) + 0.042 * ridge(u + 0.06, 57.0);
	vec3 far_rock = mix(vec3(0.40, 0.49, 0.62), horizon, 0.30);
	air = mix(far_rock, air, smoothstep(far_line - 0.002, far_line + 0.002, h));
	vec3 gorge = mix(vec3(0.095, 0.15, 0.25), vec3(0.31, 0.39, 0.51), smoothstep(-0.65, 0.03, h));
	COLOR = mix(gorge, air, smoothstep(near_line - 0.002, near_line + 0.002, h));
}
