shader_type canvas_item;
// Source-pixel pose is unchanged at the paws and face. Only the free end of
// the tail shifts; clock comes from physics so editing freezes the gesture.
uniform float tail_phase = 0.0;
uniform float tail_amount = 1.0;
uniform float sniff = 0.0;
uniform float heat = 0.0;
uniform float alarm = 0.0;
uniform vec2 face_offset = vec2(0.);
uniform bool foreground_only = false;
// Data texture, not an sRGB color texture. It shares the deformed source UV.
uniform sampler2D coat_mask : filter_linear, repeat_disable;
uniform bool coat_enabled = false;
uniform float cream_cooling : hint_range(0.0, 1.0) = 0.0;
uniform vec4 fur_shadow : source_color;
uniform vec4 fur_mid : source_color;
uniform vec4 fur_light : source_color;
uniform vec4 accent_shadow : source_color;
uniform vec4 accent_mid : source_color;
uniform vec4 accent_light : source_color;
varying vec4 tint;

vec3 paint_ramp(vec3 shadow, vec3 mid, vec3 light, float shade) {
	return shade < .67 ? mix(shadow, mid, shade / .67)
		: mix(mid, light, (shade - .67) / .33);
}

vec3 coated(vec3 base, vec2 uv) {
	if (!coat_enabled) {
		return base;
	}
	vec3 weights = texture(coat_mask, uv).rgb;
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

void vertex() {
	tint = COLOR;
}

float face_stroke(vec2 p, vec2 a, vec2 b, float radius) {
	vec2 step_to = b - a;
	vec2 offset = p - a;
	float t = clamp(dot(offset, step_to) / dot(step_to, step_to), 0., 1.);
	return 1. - smoothstep(radius - .7, radius + .7, length(offset - step_to * t));
}

void fragment() {
	vec2 uv = UV;
	float tail = (1.0 - smoothstep(0.13, 0.39, uv.x)) * smoothstep(0.19, 0.33, uv.y) * (1.0 - smoothstep(0.75, 0.91, uv.y));
	uv.y -= sin(tail_phase) * 0.033 * tail * tail_amount;
	uv.x -= cos(tail_phase) * 0.010 * tail * tail_amount;
	float head = smoothstep(0.48, 0.65, uv.x) * (1.0 - smoothstep(0.46, 0.72, uv.y));
	uv.y -= 0.020 * sniff * head;
	vec4 texel = texture(TEXTURE, uv);
	texel.rgb = coated(texel.rgb, uv);
	if (alarm > .001) {
		vec2 face = uv / TEXTURE_PIXEL_SIZE - face_offset;
		// Redraw the little smile as a dark, shallow open mouth. Color for the
		// muzzle comes from the same painted cel, with feathered boundaries.
		vec2 muzzle = face - vec2(273., 163.);
		float replace_smile = 1. - smoothstep(.60, 1., length(muzzle / vec2(16.7, 9.0)));
		vec2 cream_uv = (vec2(face.x, 171.) + face_offset) * TEXTURE_PIXEL_SIZE;
		vec3 cream = coated(texture(TEXTURE, cream_uv).rgb, cream_uv);
		texel.rgb = mix(texel.rgb, cream, replace_smile * alarm);
		float opening = 1. - smoothstep(.82, 1.08, length((face - vec2(273., 164.5)) / vec2(10.3, 5.3)));
		float tongue = 1. - smoothstep(.73, 1.06, length((face - vec2(273., 167.)) / vec2(5.0, 1.45)));
		vec3 ink = vec3(.24,.065,.28);
		texel.rgb = mix(texel.rgb, mix(ink, vec3(.78,.31,.48), tongue * .66), opening * alarm);
		float brows = max(max(face_stroke(face,vec2(217.,115.),vec2(227.,107.),2.2),
			face_stroke(face,vec2(227.,107.),vec2(240.,107.8),2.1)),
			face_stroke(face,vec2(272.,101.),vec2(284.,99.),1.8));
		texel.rgb = mix(texel.rgb, ink, brows * alarm * .74);
	}
	COLOR = texel * tint;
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
