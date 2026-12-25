shader_type sky;

// A fixed, seamless firmament. No time dependency or volumetric passes.
float seed(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float dust(vec3 p) {
	vec3 q = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec3 x = vec3(1, 0, 0);
	vec3 y = vec3(0, 1, 0);
	vec3 z = vec3(0, 0, 1);
	return mix(mix(mix(seed(q), seed(q+x), f.x), mix(seed(q+y), seed(q+y+x), f.x), f.y),
		mix(mix(seed(q+z), seed(q+z+x), f.x), mix(seed(q+z+y), seed(q+x+y+z), f.x), f.y), f.z);
}

float stars(vec3 p) {
	float h = seed(floor(p));
	float d = length(fract(p) - 0.5);
	return smoothstep(0.94, 1.0, h) * (1.0 - smoothstep(0.0, 0.22, d));
}

void sky() {
	vec3 d = EYEDIR;
	float mist = dust(d * 6.0) * 0.67 + dust(d * 15.0) * 0.25 + dust(d * 38.0) * 0.08;
	float rim = pow(1.0 - abs(d.y), 4.5);
	vec3 field = mix(vec3(0.025,0.033,0.107), vec3(0.24,0.15,0.40), rim);
	float arc = abs(dot(d, normalize(vec3(0.25, 0.85, 0.52))) + mist * 0.25 - 0.18);
	field += vec3(0.41,0.31,0.65) * (1.0 - smoothstep(0.0,0.35,arc)) * mist;
	field += vec3(0.13,0.25,0.41) * smoothstep(0.40, 0.82, mist);
	field += vec3(0.72,0.82,1.0) * (stars(d*65.0) + 1.4 * stars(d*145.0));
	vec3 axis = normalize(vec3(1.0, 0.235, -0.34));
	float moon = distance(d,axis);
	field += vec3(0.38,0.32,0.48) * exp(-moon * 7.5);
	field = mix(field, vec3(0.82,0.81,1.0) * (0.88 + dust(d*44.0)*0.26), 1.0 - smoothstep(0.101,0.104,moon));
	field += vec3(0.51,0.38,0.27) * (1.0 - smoothstep(0.0005,0.0018,abs(moon-0.117)));
	COLOR = field;
}
