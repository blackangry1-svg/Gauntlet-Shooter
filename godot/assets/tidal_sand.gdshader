shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform bool surf = false;
varying vec2 plane;

float seed(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.101,0.109,0.097));
	q += dot(q,q.yzx+31.43);
	return fract((q.x+q.y)*q.z);
}
float tidal_noise(vec2 p) {
	vec2 q = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(seed(q), seed(q+vec2(1,0)),f.x),
		mix(seed(q+vec2(0,1)),seed(q+vec2(1,1)),f.x),f.y);
}
void vertex() {
	plane = (MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}
void fragment() {
	vec2 p = floor(plane*33.0)*0.030303;
	float distance_in = min(p.x,p.y)+130.5;
	float shore = max(p.x,p.y);
	float grain = seed(p);
	float dune = tidal_noise(p * 0.42);
	float curl = sin(shore*0.75+sin(shore*0.27)+TIME*0.42) + sin(shore*2.31 - TIME*0.56)*0.35;
	float wave = distance_in - 1.8 - curl*0.42 - sin(TIME*1.32 + shore*0.17)*0.73;
	if (surf || wave < 0.05) {
		float shallow = smoothstep(-12.0,0.0,wave);
		float streak = tidal_noise(vec2(p.x*1.3,p.y*4.0) + vec2(0.6,-0.81)*TIME);
		float peak = sin(wave*4.3-TIME*2.3+curl+streak)*0.5+0.5;
		vec3 sea = mix(vec3(0.035,0.20,0.33),vec3(0.14,0.55,0.59),shallow);
		sea += vec3(0.12,0.14,0.2) * floor(streak*5.0)*0.2;
		sea += vec3(0.38,0.28,0.16) * step(1.70,peak+streak);
		float foam = 1.0-smoothstep(0.0,0.10+streak*0.46,abs(wave));
		foam += smoothstep(1.48,1.92,peak + streak)*shallow;
		ALBEDO = mix(sea,vec3(0.88,0.95,0.91),clamp(foam,0.0,1.0));
	} else {
		float ripples = sin(p.y*7.6 + 5.2*dune + p.x*2.4);
		vec3 sand = mix(vec3(0.60,0.415,0.295),vec3(0.935,0.755,0.505),0.34+dune*0.52);
		sand += 0.062 * (grain-0.5) + 0.029*floor(ripples*1.9);
		sand -= step(0.994,grain)*0.21;
		sand *= mix(vec3(0.65,0.69,0.74),vec3(1.0),smoothstep(2.7,5.4,distance_in+curl*0.26));
		sand += vec3(0.14,0.10,0.07)*(1.0-smoothstep(0.0,0.10,wave));
		ALBEDO = sand;
	}
}
