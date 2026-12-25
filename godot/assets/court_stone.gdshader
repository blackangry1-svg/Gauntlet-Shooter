shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D stone_tiles : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 ink : source_color;
uniform vec3 accent : source_color;
uniform int court;

float line_width(float d, float w) {
	return 1.0 - smoothstep(w,w+max(fwidth(d)*0.71,0.01),abs(d));
}
void fragment() {
	vec2 p = abs(UV-0.5)*44.94;
	float r = length(p);
	float tile = texture(stone_tiles,UV * 11.0).g;
	vec2 f = vec2(max(p.x,p.y),min(p.x,p.y));
	float oct = max(f.x,0.7071*(f.x+f.y));
	float edge = line_width(f.x-21.7,0.09) + line_width(f.x-21.33,0.027);
	float rings = line_width(oct-17.1,0.11) + line_width(oct-16.63,0.044);
	rings += line_width(r-7.4,0.09)+line_width(r-7.01,0.038);
	rings += line_width(r-6.45,0.046)+line_width(r-1.65,0.055);
	float arrow = line_width(abs(f.x-16.9)+f.y-2.43,0.095);
	float crown = line_width(f.y+abs(f.x-5.68)*0.42-1.12,0.045)*step(3.35,f.x);
	float inner = max(f.x*0.45+f.y*1.23,f.x);
	float mark = abs(inner-3.67);
	if (court == 0) {
		mark = min(abs(p.y-2.5+p.x*0.78),abs(p.y-1.0+p.x*0.78));
		mark = min(mark,p.x);
	} else if (court == 1) {
		mark = min(abs(p.y-1.24-sin((UV.x-0.5)*63.0)*0.39),abs(p.y-2.32-sin((UV.x-0.5)*63.0)*0.39));
	} else if (court == 2) {
		mark = min(abs(p.x+p.y*0.65-2.67),abs(p.x-p.y*0.64));
	} else if (court == 3) {
		mark = min(abs(f.y-abs(f.x-2.67)),abs(oct-3.76));
	} else {
		mark = min(abs(inner-3.67),abs(f.x+f.y-3.98));
	}
	float crest = line_width(mark,0.113)*step(1.71,r)*step(r,4.01);
	vec3 base = ink*(0.53+tile*1.1)+vec3(tile*0.21);
	base *= 0.83+0.17*smoothstep(2.1,6.1,f.y);
	float border = clamp((edge+rings+arrow)*0.67,0.0,1.0);
	vec3 stone = mix(base,vec3(0.68,0.46,0.21)*(0.58+tile),border);
	ALBEDO = mix(stone,accent,max(crest*0.86,crown*0.52));
}
