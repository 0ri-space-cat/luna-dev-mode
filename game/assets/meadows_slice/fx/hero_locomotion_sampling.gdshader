shader_type canvas_item;
#include "res://assets/meadows_slice/fx/temporary_pigment.gdshaderinc"
#include "res://assets/meadows_slice/fx/remote_pigment.gdshaderinc"
#include "res://assets/meadows_slice/fx/pink_rain_mix.gdshaderinc"
#include "res://assets/meadows_slice/fx/hack_distortion_uv.gdshaderinc"
uniform vec4 source_bounds = vec4(0.0,0.0,1.0,1.0);
varying vec4 sprite_tint;
void vertex() { sprite_tint = COLOR; }
void fragment() {
	vec2 native_sample_uv = UV;
	vec4 native_sample_bounds = source_bounds;
	#include "res://assets/meadows_slice/fx/native_source_sampling.gdshaderinc"
	COLOR = native_color * sprite_tint;
	vec2 local_uv = (UV-source_bounds.xy)/max(source_bounds.zw-source_bounds.xy,vec2(0.00001));
	COLOR.rgb = rain_mix(temporary_hero_pigment(remote_hero_pigment(COLOR.rgb)),local_uv);
	COLOR = hack_blocks(COLOR,native_sample_uv,native_sample_bounds);
}
