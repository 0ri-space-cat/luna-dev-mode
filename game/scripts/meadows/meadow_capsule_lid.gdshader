shader_type canvas_item;

uniform bool lower = false;

void fragment() {
	vec4 tex = COLOR;
	// Follow the belt of the approved illustration. The whole latch belongs
	// to the lower shell so it never splits into two loose halves.
	float seam = 0.572 - 0.105 * pow(abs((UV.x - 0.49) * 2.0), 3.0);
	float latch = length((UV - vec2(0.742, 0.562)) / vec2(0.166, 0.186));
	float edge = smoothstep(-0.002, 0.002, UV.y - seam);
	float keep_low = max(edge, 1.0 - smoothstep(0.992, 1.015, latch));
	tex.a *= lower ? keep_low : (1.0 - keep_low);
	COLOR = tex;
}
