shader_type sky;

uniform sampler2D horizon : source_color, filter_linear, repeat_enable;

// Positive X faces along the beach. The sun sits a little seaward of the path.
void sky() {
	float longitude = atan(EYEDIR.z, EYEDIR.x) / TAU;
	float angle = asin(clamp(EYEDIR.y, -1.0, 1.0)) / PI;
	COLOR = texture(horizon, vec2(longitude + 0.705, clamp(0.529-angle,0.002,0.998))).rgb;
}
