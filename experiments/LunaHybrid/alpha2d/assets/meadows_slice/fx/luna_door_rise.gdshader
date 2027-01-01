shader_type canvas_item;
#include "res://alpha2d/assets/meadows_slice/fx/hack_distortion_uv.gdshaderinc"
render_mode unshaded;

// The sprite moves up from the physical threshold. Only the part above
// that fixed plane is shown; the art itself is never stretched or sliced.
uniform float reveal : hint_range(0.0,1.0) = 1.0;

varying vec4 sprite_tint;
void vertex() { sprite_tint = COLOR; }
void fragment() {
	#include "res://alpha2d/assets/meadows_slice/fx/ground_item_sampling.gdshaderinc"
	COLOR = ground_color * sprite_tint;
	if (reveal < 0.99999) {
		float feather = TEXTURE_PIXEL_SIZE.y * 1.5;
		COLOR.a *= 1.0 - smoothstep(reveal - feather, reveal + feather, UV.y);
	}
	COLOR = hack_blocks(COLOR, native_sample_uv, native_sample_bounds);
}
