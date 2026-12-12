shader_type canvas_item;
// Source-pixel pose is unchanged at the paws and face. Only the free end of
// the tail shifts; clock comes from physics so editing freezes the gesture.
uniform float tail_phase = 0.0;
uniform float tail_amount = 1.0;
uniform float sniff = 0.0;
uniform float heat = 0.0;
uniform bool foreground_only = false;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 uv = UV;
	float tail = (1.0 - smoothstep(0.13, 0.39, uv.x)) * smoothstep(0.19, 0.33, uv.y) * (1.0 - smoothstep(0.75, 0.91, uv.y));
	uv.y -= sin(tail_phase) * 0.033 * tail * tail_amount;
	uv.x -= cos(tail_phase) * 0.010 * tail * tail_amount;
	float head = smoothstep(0.48, 0.65, uv.x) * (1.0 - smoothstep(0.46, 0.72, uv.y));
	uv.y -= 0.020 * sniff * head;
	COLOR = texture(TEXTURE, uv) * tint;
	if (heat > .001) {
		vec2 edge_sample = 2.7 * TEXTURE_PIXEL_SIZE;
		float nearby = min(min(texture(TEXTURE,uv + vec2(edge_sample.x,0.)).a,
			texture(TEXTURE,uv - vec2(edge_sample.x,0.)).a),
			min(texture(TEXTURE,uv + vec2(0.,edge_sample.y)).a,
			texture(TEXTURE,uv - vec2(0.,edge_sample.y)).a));
		float edge = clamp(COLOR.a - nearby, 0., 1.);
		float shift = .19 * heat + .67 * heat * edge;
		vec3 ember = mix(vec3(1.,.42,.19),vec3(1.,.70,.31), edge);
		COLOR.rgb = mix(COLOR.rgb, ember, shift);
	}
	if (foreground_only) {
		// Redraw the same animated head/ears and tail in front of the rider.
		// The fox's shoulder, back and legs stay on the normal body layer.
		float head_edge = mix(0.575, 0.695, smoothstep(0.44, 0.79, uv.x));
		float head_front = smoothstep(0.39, 0.425, uv.x)
			* (1.0 - smoothstep(head_edge - 0.007, head_edge + 0.006, uv.y));
		float tail_front = (1.0 - smoothstep(0.31, 0.345, uv.x))
			* (1.0 - smoothstep(0.74, 0.80, uv.y));
		COLOR.a *= max(head_front, tail_front);
	}
}
