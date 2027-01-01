shader_type canvas_item;
#include "res://alpha2d/assets/meadows_slice/fx/temporary_pigment.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/hack_distortion_uv.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/lake_waterline.gdshaderinc"
varying float lake_world_y;
#include "res://alpha2d/assets/meadows_slice/fx/pink_rain_mix.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/characters/magnified_ink.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/characters/fox/motion_uv.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/characters/fox/idle_eyelids.gdshaderinc"
uniform float dormant : hint_range(0.0, 1.0) = 0.0;
// Source-pixel pose is unchanged at the paws and face. Only the free end of
// the tail shifts; clock comes from physics so editing freezes the gesture.
uniform float tail_phase = 0.0;
uniform float tail_amount = 1.0;
uniform float sniff = 0.0;
uniform float heat = 0.0;
uniform float alarm = 0.0;
uniform vec2 face_offset = vec2(0.);
uniform bool foreground_only = false;
#include "res://alpha2d/assets/meadows_slice/characters/fauna_coat.gdshaderinc"
varying vec4 tint;

void vertex() { VERTEX.y += lake_rise_offset; lake_world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
	tint = COLOR;
}

float face_stroke(vec2 p, vec2 a, vec2 b, float radius) {
	vec2 step_to = b - a;
	vec2 offset = p - a;
	float t = clamp(dot(offset, step_to) / dot(step_to, step_to), 0., 1.);
	return 1. - smoothstep(radius - .7, radius + .7, length(offset - step_to * t));
}

void fragment() {
	vec2 uv = meadow_fox_motion_uv(UV, tail_phase, tail_amount, sniff);
	vec2 native_sample_uv = uv;
	vec4 native_sample_bounds = vec4(0.0,0.0,1.0,1.0);
	#include "res://alpha2d/assets/meadows_slice/fx/native_source_sampling.gdshaderinc"
	vec4 texel = native_color;
	uv = native_sample_uv;
	// Raw UV scale is used for the gate, so wagging tails cannot flicker.
	float texels_per_pixel = max(length(dFdx(UV) / TEXTURE_PIXEL_SIZE),
		length(dFdy(UV) / TEXTURE_PIXEL_SIZE));
	float ink_amount = magnified_ink_amount(texel, texels_per_pixel);
	if (ink_amount > 0.0) {
		vec2 p = TEXTURE_PIXEL_SIZE * 0.88;
		texel.rgb = magnified_ink(texel, texture(TEXTURE, uv - vec2(p.x, 0.0)),
			texture(TEXTURE, uv + vec2(p.x, 0.0)), texture(TEXTURE, uv - vec2(0.0, p.y)),
			texture(TEXTURE, uv + vec2(0.0, p.y)), ink_amount);
	}
	texel.rgb = coated(fox_eyelid_color(texel.rgb, uv, TEXTURE_PIXEL_SIZE), uv);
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
	texel.rgb = temporary_pigment(texel.rgb);
	COLOR = texel * tint;
	if (heat > .001) {
		vec2 edge_sample = 2.7 * TEXTURE_PIXEL_SIZE;
		float nearby = min(min(texture(TEXTURE,uv + vec2(edge_sample.x,0.)).a,
			texture(TEXTURE,uv - vec2(edge_sample.x,0.)).a),
			min(texture(TEXTURE,uv + vec2(0.,edge_sample.y)).a,
			texture(TEXTURE,uv - vec2(0.,edge_sample.y)).a));
		// At giant scales, the same source radius turns into a broad,
		// square-sampled border. Keep this interior light near the silhouette.
		float giant_rim = 1.0 - smoothstep(0.61, 0.95, texels_per_pixel);
		if (giant_rim > 0.0) {
			vec2 dx = dFdx(UV) * 4.6;
			vec2 dy = dFdy(UV) * 4.6;
			vec2 a = (dx + dy) * 0.707107;
			vec2 b = (dx - dy) * 0.707107;
			float cardinal = min(min(texture(TEXTURE,uv + dx).a, texture(TEXTURE,uv - dx).a),
				min(texture(TEXTURE,uv + dy).a, texture(TEXTURE,uv - dy).a));
			float diagonal = min(min(texture(TEXTURE,uv + a).a, texture(TEXTURE,uv - a).a),
				min(texture(TEXTURE,uv + b).a, texture(TEXTURE,uv - b).a));
			nearby = mix(nearby, min(cardinal, diagonal), giant_rim);
		}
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
	float luma = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(COLOR.rgb, vec3(luma), dormant);
	COLOR.rgb = rain_mix(COLOR.rgb, UV);
	COLOR = hack_blocks(COLOR, native_sample_uv, native_sample_bounds);
	COLOR = lake_water_occlusion(COLOR, lake_world_y);
}
