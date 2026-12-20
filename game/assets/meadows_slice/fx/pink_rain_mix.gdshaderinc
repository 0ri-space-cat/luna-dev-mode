uniform bool rain_inking = false;
uniform vec4 rain_ink = vec4(1.0, 0.44, 0.76, 1.0);
uniform vec2 rain_rows = vec2(1.1, 1.1);

vec3 rain_mix(vec3 sprite_color, vec2 sprite_uv) {
	if (!rain_inking) {
		return sprite_color;
	}
	float edge = 0.003;
	float active = smoothstep(rain_rows.x-edge, rain_rows.x, sprite_uv.y)
		* (1.0-smoothstep(rain_rows.y, rain_rows.y+edge, sprite_uv.y));
	// Replace the RGB on the real sample. Never lay another antialiased
	// silhouette over it, and never resample the unanimated tail here.
	return mix(sprite_color, rain_ink.rgb, active * rain_ink.a);
}
