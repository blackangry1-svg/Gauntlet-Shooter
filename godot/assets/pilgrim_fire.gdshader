shader_type spatial;
render_mode unshaded, shadows_disabled;

void vertex() {
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x,0.0,INV_VIEW_MATRIX[0].z));
	vec3 up = vec3(0.0,1.0,0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side,0.0),vec4(up,0.0),vec4(cross(side,up),0.0),MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = vec2(UV.x*2.0-1.0,1.0-UV.y);
	float t = TIME*3.9;
	float x = p.x+p.y*(0.20*sin(9.5*p.y-t*1.3) + 0.19*sin(15.5*p.y-t));
	float height = 0.56+0.050*sin(t)+0.05*sin(t*1.5);
	float tongue = abs(x)*1.23 + p.y/height;
	tongue += 0.36*max(0.0,0.19-p.y)*abs(x);
	float left = abs(x+0.245-p.y*0.11)*3.15+p.y/(0.35+0.086*sin(t+2.3));
	float right = abs(x-0.25+p.y*0.18)*3.15+p.y/(0.38+0.08*sin(t*1.7-0.7));
	float d = min(tongue,min(left,right)) + 0.08*sin(x*25.0-t*0.6+p.y*5.0);
	float foot = smoothstep(0.0,0.08,p.y);
	float fire = (1.0-smoothstep(0.88,1.0,d))*foot*(1.0-smoothstep(0.53,0.71,abs(p.x)));
	float halo = max(0.0,1.0-length(vec2(p.x*0.94,(p.y-0.18)*1.20)));
	float spark = 0.0;
	for(int i=0; i<5; i++) {
		float n = float(i);
		float h = fract(t*0.17+n*0.39);
		vec2 mote = vec2(0.47*sin(4.6*n+h*3.1)+0.05*cos(h*15.0),0.22+h*0.77);
		spark += (1.0-smoothstep(0.009,0.028,length((p-mote)*vec2(1.0,1.65))))*(1.0-h);
	}
	vec3 hue = mix(vec3(1.0,0.25,0.034),vec3(1.0,0.72,0.135),1.0-smoothstep(0.61,0.70,d));
	hue = mix(hue,vec3(1.0,0.96,0.64),1.0-smoothstep(0.42,0.52,d));
	ALBEDO = mix(hue,vec3(1.0,0.88,0.27),spark);
	ALPHA = min(1.0,fire+spark+0.80*halo*halo*foot);
}
