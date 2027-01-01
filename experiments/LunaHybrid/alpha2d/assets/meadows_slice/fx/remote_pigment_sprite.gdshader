shader_type canvas_item;
#include "res://alpha2d/assets/meadows_slice/fx/temporary_pigment.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/hack_distortion_uv.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/remote_pigment.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/pink_rain_mix.gdshaderinc"
uniform bool hero_preview = false;
varying vec4 sprite_tint;
void vertex() { sprite_tint = COLOR; }
void fragment() {
	#include "res://alpha2d/assets/meadows_slice/fx/ground_item_sampling.gdshaderinc"
	COLOR = ground_color * sprite_tint;
	COLOR.rgb = rain_mix(hero_preview ? temporary_hero_pigment(remote_hero_pigment(COLOR.rgb)) : temporary_pigment(remote_pigment(COLOR.rgb)), UV);
	COLOR = hack_blocks(COLOR, native_sample_uv, native_sample_bounds);
}
