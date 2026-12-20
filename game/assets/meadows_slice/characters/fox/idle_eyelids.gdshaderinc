// Shared painted eyelids on the original standing cel; scanner and live fox.
uniform sampler2D lids_cel : filter_linear, repeat_disable;
uniform float eyelid = 0.0;

float feathered_box(vec2 p, vec2 low, vec2 high) {
	vec2 enter = smoothstep(low, low + vec2(5.0), p);
	vec2 leave = 1.0 - smoothstep(high - vec2(5.0), high, p);
	return enter.x * enter.y * leave.x * leave.y;
}

float closing_lid(float y, float top, float bottom) {
	float tip = mix(top - 5.0, bottom + 5.0, eyelid);
	return 1.0 - smoothstep(tip - 4.0, tip + 4.0, y);
}

vec3 fox_eyelid_color(vec3 base, vec2 uv, vec2 texel) {
	if (eyelid <= 0.0) {
		return base;
	}
	// Both figures are authored, but their faces are horizontally offset.
	// Register and reveal only the eyelid paintings; keep the base alpha.
	vec2 p = uv / texel;
	float near_eye = feathered_box(p, vec2(203.0, 100.0), vec2(259.0, 164.0))
		* closing_lid(p.y, 100.0, 164.0);
	float far_eye = feathered_box(p, vec2(265.0, 98.0), vec2(299.5, 146.0))
		* closing_lid(p.y, 98.0, 146.0);
	vec4 lids = texture(lids_cel, uv + vec2(-3.0, 0.0) * texel);
	return mix(base, lids.rgb, max(near_eye, far_eye) * smoothstep(0.9, 1.0, lids.a));
}
