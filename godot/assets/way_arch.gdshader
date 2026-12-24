shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform bool lunar = false;

void vertex() {
	// Keep the arch vertical and readable from either approach.
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x,0.0,INV_VIEW_MATRIX[0].z));
	vec3 up = vec3(0.0,1.0,0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side,0.0),vec4(up,0.0),vec4(cross(side,up),0.0),MODEL_MATRIX[3]);
}

float line_at(float d, float w, float aa) {
	return 1.0-smoothstep(w,w+aa,abs(d));
}

void fragment() {
	vec2 p = vec2(UV.x-0.5,0.5-UV.y)*2.0;
	float r = length(p);
	float aa = max(fwidth(r),0.004);
	float a = atan(p.y,p.x+0.00001);
	vec3 jewel = lunar ? vec3(0.1,0.78,1.0) : vec3(1.0,0.44,0.045);
	vec3 gilt = lunar ? vec3(0.84,0.94,1.0) : vec3(1.0,0.86,0.53);
	float warp = 0.034*sin(5.0*a+TIME-r*8.0);
	float river = 0.5+0.5*sin(28.0*(r+warp)+TIME*2.0);
	float markings = line_at(r-0.80,0.011,aa)+line_at(r-0.924,0.013,aa);
	float signet = abs(sin(a*12.0-TIME*0.34));
	markings += line_at(abs(r-0.86)+0.14*signet-0.047,0.007,aa);
	markings += line_at(r-0.76,0.005,aa);
	float height = p.y*1.35;
	vec2 coin = vec2(p.x,height);
	float dist = length(coin);
	float seal = 1.0-smoothstep(0.26,0.26+aa,dist);
	if (lunar) {
		seal *= smoothstep(0.225,0.225+aa,length(coin-vec2(0.10,0.09)));
	} else {
		seal += line_at(abs(dist-0.393)+0.25*abs(sin(atan(coin.y,coin.x+0.00001)*6.0))-0.095,0.017,aa);
	}
	float crosshair = min(abs(p.x),abs(p.y)) + 0.057*r;
	float light = line_at(crosshair-0.005,0.006,aa)*(1.0-smoothstep(0.15,0.9,r));
	vec3 base = vec3(0.031,0.026,0.09) + jewel*(0.08 + 0.21*river + 0.24*r*r);
	ALBEDO = mix(base,gilt,clamp(seal+markings+light,0.0,1.0));
	ALPHA = (1.0-smoothstep(0.935,0.95+aa,r))*min(1.0,0.91+markings+seal);
}
