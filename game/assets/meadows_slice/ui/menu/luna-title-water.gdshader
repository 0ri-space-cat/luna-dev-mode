shader_type canvas_item;
render_mode unshaded;

float window_mask(vec2 p, vec2 lo, vec2 hi) {
	vec2 enter = smoothstep(lo, lo + vec2(5.0), p);
	vec2 leave = vec2(1.0) - smoothstep(hi - vec2(5.0), hi, p);
	return enter.x * enter.y * leave.x * leave.y;
}

void fragment() {
	vec2 px = UV * vec2(1280.0,720.0);
	vec4 still = texture(TEXTURE, UV);
	// The cool, saturated water pixels are isolated from the figures, pink
	// crystals, logo and leaves even where their silhouettes overlap a window.
	float water = smoothstep(0.13,0.31, min(still.g,still.b) - still.r);
	float falls = max(window_mask(px,vec2(562.0,174.0),vec2(593.0,238.0)),
		window_mask(px,vec2(625.0,442.0),vec2(648.0,521.0)));
	falls = max(falls,window_mask(px,vec2(936.0,427.0),vec2(991.0,500.0)));
	falls = max(falls,window_mask(px,vec2(1133.0,321.0),vec2(1181.0,426.0)));
	falls = max(falls,window_mask(px,vec2(1197.0,193.0),vec2(1237.0,334.0)));
	float pond = window_mask(px,vec2(872.0,508.0),vec2(1096.0,587.0));
	vec2 offset = vec2(sin(px.y * 0.109 - TIME * 1.65) * 1.45 * pond,
		sin(px.y * 0.145 - TIME * 2.25 + 0.016 * px.x) * 1.65 * falls);
	vec3 moving = texture(TEXTURE,UV+offset*TEXTURE_PIXEL_SIZE).rgb;
	float current = clamp(falls + pond,0.0,1.0) * water;
	vec3 rgb = mix(still.rgb,moving,current * 0.70);
	float sheen = pow(max(0.0,sin(px.y*0.095 + px.x*0.016 - TIME*2.35)),8.0);
	rgb += vec3(0.10,0.63,0.87) * sheen * current * 0.068;
	COLOR = vec4(rgb,still.a);
}
