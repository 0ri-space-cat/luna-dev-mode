shader_type canvas_item;
#include "res://alpha2d/assets/meadows_slice/fx/temporary_pigment.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/hack_distortion_uv.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/lake_waterline.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/remote_pigment.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/pink_rain_mix.gdshaderinc"
varying float lake_world_y;
uniform float phase = 0.0;
varying vec4 sprite_tint;
void vertex() { VERTEX.y += lake_rise_offset; lake_world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y; sprite_tint = COLOR; }
void fragment() {
	vec2 native_sample_uv = UV;
	vec4 native_sample_bounds = vec4(0.0,0.0,1.0,1.0);
	#include "res://alpha2d/assets/meadows_slice/fx/native_source_sampling.gdshaderinc"
	vec4 c = native_color * sprite_tint;
	// Only the translucent pastel material shifts; dark outline and face do not.
	float bright = smoothstep(0.39, 0.77, max(c.r, max(c.g, c.b)));
	float t = sin(phase + UV.x * 2.4 - UV.y * 1.7);
	vec3 shifted = mix(c.rgb, t > 0.0 ? c.gbr : c.brg, abs(t) * 0.30 * bright);
	COLOR = vec4(rain_mix(temporary_pigment(remote_pigment(shifted)), UV), c.a);
	COLOR = hack_blocks(COLOR, native_sample_uv, native_sample_bounds);
	COLOR = lake_water_occlusion(COLOR, lake_world_y);
}
