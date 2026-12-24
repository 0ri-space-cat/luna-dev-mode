shader_type canvas_item;
uniform float phase = 0.0;
void fragment() {
	vec4 c = COLOR;
	// Only the translucent pastel material shifts; dark outline and face do not.
	float bright = smoothstep(0.39, 0.77, max(c.r, max(c.g, c.b)));
	float t = sin(phase + UV.x * 2.4 - UV.y * 1.7);
	vec3 shifted = mix(c.rgb, t > 0.0 ? c.gbr : c.brg, abs(t) * 0.30 * bright);
	COLOR = vec4(shifted, c.a);
}
