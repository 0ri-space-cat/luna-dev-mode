shader_type canvas_item;
// Source-pixel pose is unchanged at the paws and face. Only the free end of
// the tail shifts; clock comes from physics so editing freezes the gesture.
uniform float tail_phase = 0.0;
uniform float tail_amount = 1.0;
uniform float sniff = 0.0;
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
}
