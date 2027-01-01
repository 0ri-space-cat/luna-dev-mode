shader_type canvas_item;
#include "res://alpha2d/assets/meadows_slice/fx/temporary_pigment.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/hack_distortion_uv.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/lake_waterline.gdshaderinc"
varying float lake_world_y;
#include "res://alpha2d/assets/meadows_slice/fx/pink_rain_mix.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/characters/magnified_ink.gdshaderinc"
uniform float dormant : hint_range(0.0, 1.0) = 0.0;
#include "res://alpha2d/assets/meadows_slice/characters/fauna_coat.gdshaderinc"
varying vec4 tint;

void vertex() { VERTEX.y += lake_rise_offset; lake_world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
	tint = COLOR;
}

void fragment() {
	vec2 native_sample_uv = UV;
	vec4 native_sample_bounds = vec4(0.0,0.0,1.0,1.0);
	#include "res://alpha2d/assets/meadows_slice/fx/native_source_sampling.gdshaderinc"
	vec4 texel = native_color;
	// Raw UV scale is used for the gate, so wagging tails cannot flicker.
	float texels_per_pixel = max(length(dFdx(UV) / TEXTURE_PIXEL_SIZE),
		length(dFdy(UV) / TEXTURE_PIXEL_SIZE));
	float ink_amount = magnified_ink_amount(texel, texels_per_pixel);
	if (ink_amount > 0.0) {
		vec2 p = TEXTURE_PIXEL_SIZE * 0.88;
		texel.rgb = magnified_ink(texel, texture(TEXTURE, UV - vec2(p.x, 0.0)),
			texture(TEXTURE, UV + vec2(p.x, 0.0)), texture(TEXTURE, UV - vec2(0.0, p.y)),
			texture(TEXTURE, UV + vec2(0.0, p.y)), ink_amount);
	}
	texel.rgb = coated(texel.rgb, native_sample_uv);
	texel.rgb = temporary_pigment(texel.rgb);
	COLOR = texel * tint;
	float luma = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(COLOR.rgb, vec3(luma), dormant);
	COLOR.rgb = rain_mix(COLOR.rgb, UV);
	COLOR = hack_blocks(COLOR, native_sample_uv, native_sample_bounds);
	COLOR = lake_water_occlusion(COLOR, lake_world_y);
}
