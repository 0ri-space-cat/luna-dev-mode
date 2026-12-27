// A reversible chroma rotation, not a flat tint. Neutral material, alpha,
// dark outlines and the source luminance remain intact.
uniform bool remote_pigment_enabled = false;
uniform float remote_pigment_hue : hint_range(0.0, 1.0) = 0.0;
vec3 remote_pigment(vec3 rgb) {
	if (!remote_pigment_enabled) { return rgb; }
	float hi = max(rgb.r, max(rgb.g, rgb.b));
	float lo = min(rgb.r, min(rgb.g, rgb.b));
	float chroma = hi - lo;
	float luma = dot(rgb, vec3(0.299, 0.587, 0.114));
	float gate = smoothstep(0.04, 0.19, chroma) * smoothstep(0.13, 0.39, luma);
	if (gate < 0.001) { return rgb; }
	float hue = 0.0;
	if (hi == rgb.r) { hue = (rgb.g - rgb.b) / max(chroma, 0.001); }
	else if (hi == rgb.g) { hue = 2.0 + (rgb.b - rgb.r) / max(chroma, 0.001); }
	else { hue = 4.0 + (rgb.r - rgb.g) / max(chroma, 0.001); }
	hue = fract(hue / 6.0 + remote_pigment_hue);
	vec3 wave = clamp(abs(fract(vec3(hue) + vec3(0.0, 2.0/3.0, 1.0/3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	vec3 chromatic = (wave - vec3(dot(wave,vec3(0.299,0.587,0.114)))) * chroma;
	// Scale the chroma into gamut, retaining the exact original brightness.
	float pos = max(0.001,max(chromatic.r,max(chromatic.g,chromatic.b)));
	float neg = max(0.001,-min(chromatic.r,min(chromatic.g,chromatic.b)));
	float fit = min(1.0,min((1.0-luma)/pos,luma/neg));
	return mix(rgb, vec3(luma) + chromatic * fit, gate);
}

// Hero skin uses warm ochre tones. Preserve them with the same soft gate
// across every authored pose, rather than washing the entire sprite.
vec3 remote_hero_pigment(vec3 rgb) {
	float skin = smoothstep(0.025,0.07,rgb.r-rgb.g)
		* smoothstep(0.025,0.08,rgb.g-rgb.b)
		* smoothstep(0.52,0.71,rgb.r);
	return mix(remote_pigment(rgb),rgb,skin);
}
