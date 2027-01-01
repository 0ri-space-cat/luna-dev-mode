// Data texture, not an sRGB color texture. It shares the deformed source UV.
uniform sampler2D coat_mask : filter_linear, repeat_disable;
uniform bool coat_enabled = false;
uniform bool fox_continuous_dye = false;
// Legacy two-zone data stores the authored ramp coordinate in B.
// Three-zone data stores rim coverage in B and derives tone from source paint.
uniform bool coat_mask_has_trim = false;
uniform float cream_cooling : hint_range(0.0, 1.0) = 0.0;
uniform vec4 fur_shadow : source_color;
uniform vec4 fur_mid : source_color;
uniform vec4 fur_light : source_color;
uniform vec4 accent_shadow : source_color;
uniform vec4 accent_mid : source_color;
uniform vec4 accent_light : source_color;
uniform vec4 trim_shadow : source_color;
uniform vec4 trim_mid : source_color;
uniform vec4 trim_light : source_color;

vec3 paint_ramp(vec3 shadow, vec3 mid, vec3 light, float shade) {
	return shade < .67 ? mix(shadow, mid, shade / .67)
		: mix(mid, light, (shade - .67) / .33);
}

#include "res://alpha2d/assets/meadows_slice/characters/knockdown/pose_palette.gdshaderinc"
uniform int knockdown_grade = 0;

// Per-cel registration against the original idle ink, preserving midtones.
uniform vec3 ink_match = vec3(0.0);

vec3 coated(vec3 base, vec2 uv) {
	float violet_ink = (1.0 - smoothstep(.10,.24,base.g)) * smoothstep(.025,.11,min(base.r,base.b)-base.g);
	base = clamp(base + ink_match * violet_ink, vec3(0.0), vec3(1.0));
	if (!coat_enabled) {
		return knockdown_grade > 0 ? pose_match(base,knockdown_grade) : base;
	}
	vec3 weights = texture(coat_mask, uv).rgb;
	if (coat_mask_has_trim) {
		float value = dot(base, vec3(.2126, .7152, .0722));
		float skin_t = smoothstep(.40, .80, value);
		float shell_t = smoothstep(.39, .87, value);
		float trim_t = smoothstep(.47, .92, value);
		vec3 skin = paint_ramp(fur_shadow.rgb, fur_mid.rgb, fur_light.rgb, skin_t);
		vec3 shell = paint_ramp(accent_shadow.rgb, accent_mid.rgb, accent_light.rgb, shell_t);
		vec3 trim = paint_ramp(trim_shadow.rgb, trim_mid.rgb, trim_light.rgb, trim_t);
		return base * (1. - clamp(weights.r + weights.g + weights.b, 0., 1.))
			+ skin * weights.r + shell * weights.g + trim * weights.b;
	}
	// Continuous source-paint dye: no spatial classification or mask seam.
	// The gentle chromatic transition follows the original peach/purple shading.
	if (fox_continuous_dye) {
		float value = dot(base, vec3(.2126, .7152, .0722));
		float chroma = max(base.r,max(base.g,base.b))-min(base.r,min(base.g,base.b));
		float fur_zone = smoothstep(-.17,.20,base.g-base.b);
		float tone = clamp((value-.30)/.69,0.,1.);
		vec3 fur_dye = paint_ramp(fur_shadow.rgb,fur_mid.rgb,fur_light.rgb,tone);
		vec3 accent_dye = paint_ramp(accent_shadow.rgb,accent_mid.rgb,accent_light.rgb,tone);
		vec3 dye = mix(accent_dye,fur_dye,fur_zone);
		float luma = dot(dye,vec3(.2126,.7152,.0722));
		vec3 vibrant = clamp(mix(vec3(luma),dye,1.42),vec3(0.),vec3(1.));
		float coverage = smoothstep(.025,.115,chroma)*smoothstep(.23,.48,value);
		return mix(base,vibrant,coverage);
	}
	vec3 fur = paint_ramp(fur_shadow.rgb, fur_mid.rgb, fur_light.rgb, weights.b);
	vec3 accent = paint_ramp(accent_shadow.rgb, accent_mid.rgb, accent_light.rgb, weights.b);
	// Cool the residual ivory highlights and coral transitions, without
	// suppressing neutral whites, dark linework or the separately drawn mouth.
	float cream = smoothstep(.57, .81, base.g) * smoothstep(.022, .099, base.r - base.b)
		* smoothstep(.001, .037, base.g - base.b);
	float coral = smoothstep(.46, .71, base.g) * smoothstep(.023, .10, base.r - base.g)
		* smoothstep(.015, .118, base.r - base.b);
	vec3 cream_shift = vec3(-.043, .014, .135) * cream;
	vec3 coral_shift = vec3(-.113, -.022, .149) * coral;
	vec3 pearl = clamp(base + mix(cream_shift, coral_shift, smoothstep(.015, .092, base.r - base.g)) * cream_cooling, vec3(0.), vec3(1.));
	return pearl * (1. - clamp(weights.r + weights.g, 0., 1.)) + fur * weights.r + accent * weights.g;
}
