shader_type sky;

uniform sampler2D horizon : source_color, filter_linear, repeat_disable;
uniform float rotation;
uniform float equator;
uniform float exposure;
uniform bool shore;
uniform vec3 ceiling_color : source_color;
uniform vec3 floor_color : source_color;

void sky() {
	float longitude = atan(EYEDIR.z, EYEDIR.x)/TAU + rotation;
	float angle = asin(clamp(EYEDIR.y, -1.0, 1.0)) / PI;
	float u = shore ? fract(longitude) : 1.0 - abs(fract(longitude)*2.0-1.0);
	float v = equator - angle * (shore ? 1.0 : 2.30);
	vec3 picture = texture(horizon,vec2(u,clamp(v,0.002,0.998))).rgb * exposure;
	float fade = smoothstep(-0.045,0.105,v)*(1.0-smoothstep(0.86,1.04,v));
	COLOR = mix(v < 0.5 ? ceiling_color : floor_color, picture, fade);
}
