shader_type canvas_item;
uniform float time_in_selection;
uniform float progress : hint_range(0.0,1.0);
uniform vec2 size_in_pixels = vec2(128.0);
uniform vec4 sprite_tint : source_color = vec4(1.0);

float strobe(float t, float start, float duration) {
	if(t < start || t >= start + duration) { return 0.0; }
	return sin(3.14159265 * (t - start) / duration);
}

vec2 glitch(vec2 p, float t, float start, float duration, float row, float signum) {
	float power = strobe(t,start,duration);
	float strip = step(row,p.y) * (1.0 - step(row + (3.0+4.0*power)/size_in_pixels.y,p.y));
	return vec2(strip*power*signum*(1.0+3.0*power)/size_in_pixels.x,strip*power);
}

void fragment() {
	vec4 original = texture(TEXTURE, UV) * sprite_tint;
	float phase = mod(time_in_selection,2.32);
	vec2 band = glitch(UV,phase,.23,.155,.20,1.0) + glitch(UV,phase,.41,.14,.56,-1.0)
		+ glitch(UV,phase,.92,.10,.41,1.0) + glitch(UV,phase,1.2,.125,.79,-1.0)
		+ glitch(UV,phase,1.9,.12,.34,1.0);
	vec4 shifted = texture(TEXTURE,clamp(UV - vec2(band.x,0.0),0.0,1.0)) * sprite_tint;
	vec3 rgb = mix(original.rgb,shifted.rgb,clamp(band.y * shifted.a,0.0,1.0));
	rgb = mix(rgb,vec3(.72,.965,1.0),clamp(band.y*.56,0.0,1.0));
	float luma = dot(rgb,vec3(.24,.62,.14));
	vec3 cold = vec3(.17647,.46275,.66667) + luma * vec3(.59,.57,.44);
	float scan = (UV.y-mod(time_in_selection*.59,1.12))/.059;
	rgb = mix(rgb,cold,(.43+.09*exp(-scan*scan))*progress);
	COLOR = vec4(rgb,original.a);
}
