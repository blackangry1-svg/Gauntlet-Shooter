shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform int pattern;
uniform float reach;
uniform float forward_shift;
uniform float progress;
uniform int shots;
varying vec2 ground;

void vertex() {
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[2].xyz));
	ground = vec2(VERTEX.x,-VERTEX.z)*size+vec2(0.0,forward_shift);
}
float line(float d,float w) {
	return 1.0-smoothstep(w,w+min(0.11,0.82*fwidth(d)+0.012),abs(d));
}
void fragment() {
	vec2 p = vec2(abs(ground.x),ground.y);
	float r = length(p);
	float border;
	float inside;
	float time_fraction;
	if (pattern == 2) {
		float d = length(vec2(p.x,p.y-clamp(p.y,0.0,reach)));
		float edge = line(d-2.21,0.054);
		float arrow = line(fract((p.x+p.y)/1.85)-0.52,0.036)*step(p.x,0.89);
		border = max(edge,arrow);
		inside = step(d,2.25);
		time_fraction = p.y/(reach+2.25);
	} else if (pattern == 3) {
		float d = p.x;
		if (shots >= 3) { d = min(d,abs(p.x-p.y*0.17166)); }
		if (shots >= 5) { d = min(d,abs(p.x-p.y*0.35374)); }
		border = line(d-0.155,0.043);
		inside = 1.0-smoothstep(0.15,0.48,d);
		time_fraction = p.y/reach;
	} else {
		float facing = pattern == 1 ? step(0.25*r,p.y) : 1.0;
		float marks = line(min(p.x,abs(p.y)),0.065)*step(reach-0.55,r);
		border = min(1.0,line(r-reach,0.055)+line(r-reach*0.87,0.029)+marks)*facing;
		inside = step(r,reach)*facing;
		time_fraction = r/reach;
	}
	float wave = line(time_fraction-progress,0.019)*inside;
	float flash = smoothstep(0.74,1.0,progress);
	float ink = max(wave,border);
	vec3 gold = mix(vec3(1.0,0.71,0.18),vec3(1.0,0.96,0.64),max(wave,flash));
	vec3 dye = pattern == 4 ? vec3(0.48,0.15,1.0) : vec3(0.93,0.105,0.048);
	if (pattern == 5) {
		dye = vec3(0.02,0.46,0.95);
		gold = vec3(0.53,0.96,1.0);
	}
	ALBEDO = mix(dye,gold,ink);
	ALPHA = clamp(ink+inside*(0.18+flash*0.18),0.0,0.94);
}
