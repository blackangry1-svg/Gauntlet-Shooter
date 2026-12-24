shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform bool anchored = false;
varying vec3 pos;
varying vec2 span;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	span = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	vec2 p = span.x > span.y ? pos.xz : pos.zx;
	float along = p.x;
	float side = (span.x > span.y ? UV.y : UV.x) - 0.5;
	float t = abs(side) * min(span.x, span.y);
	float edge = min(span.x, span.y) * 0.5 - t;
	float gap = abs(fract(along / 2.25 + 0.5) - 0.5);
	float diamond = abs(gap * 2.25 + t - 0.78);
	float thread = min(abs(edge-0.34), min(diamond, abs(t-0.06)));
	float cap = 1.0 - smoothstep(0.0, 0.12, edge);
	float ink = 1.0 - smoothstep(0.035,0.095,thread);
	float wave = 0.5 + 0.5 * sin(along * 1.4 - TIME * 1.8);
	vec3 slate = anchored ? vec3(0.24,0.12,0.12) : vec3(0.07,0.105,0.26);
	vec3 light = anchored ? vec3(1.0,0.72,0.27) : vec3(0.46,0.93,1.0);
	float file = 1.0 - smoothstep(0.0,0.014,abs(gap-0.5));
	ALBEDO = mix(slate * (1.0 - 0.4 * file), light, max(cap, ink * 0.85) + (anchored ? 0.08 : 0.15 * wave));
}
