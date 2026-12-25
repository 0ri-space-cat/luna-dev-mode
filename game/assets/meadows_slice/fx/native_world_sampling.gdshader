shader_type canvas_item;
#include "res://assets/meadows_slice/fx/hack_distortion_uv.gdshaderinc"
varying vec4 sprite_tint;
void vertex() { sprite_tint = COLOR; }
void fragment() {
	#include "res://assets/meadows_slice/fx/ground_item_sampling.gdshaderinc"
	COLOR = ground_color * sprite_tint;
	COLOR = hack_blocks(COLOR, native_sample_uv, native_sample_bounds);
}
