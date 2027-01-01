shader_type canvas_item;
#include "res://alpha2d/assets/meadows_slice/fx/hack_distortion_uv.gdshaderinc"
render_mode unshaded;
// Exactly the same screen-pixel footprint sampler as physical items.
// Sample the full original texture, never a pre-resized icon or mip level.
varying vec4 sprite_tint;
void vertex() { sprite_tint = COLOR; }
void fragment() {
	#include "res://alpha2d/assets/meadows_slice/fx/ground_item_sampling.gdshaderinc"
	COLOR = ground_color * sprite_tint;
	COLOR = hack_blocks(COLOR, native_sample_uv, native_sample_bounds);
}
