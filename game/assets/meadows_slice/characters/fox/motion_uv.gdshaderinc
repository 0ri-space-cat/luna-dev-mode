// The visible fox and its targeting contour must sample the same pose.
vec2 meadow_fox_motion_uv(vec2 uv, float phase, float amount, float sniff) {
	float tail = (1.0 - smoothstep(0.13, 0.39, uv.x)) * smoothstep(0.19, 0.33, uv.y) * (1.0 - smoothstep(0.75, 0.91, uv.y));
	uv.y -= sin(phase) * 0.033 * tail * amount;
	uv.x -= cos(phase) * 0.010 * tail * amount;
	float head = smoothstep(0.48, 0.65, uv.x) * (1.0 - smoothstep(0.46, 0.72, uv.y));
	uv.y -= 0.020 * sniff * head;
	return uv;
}
