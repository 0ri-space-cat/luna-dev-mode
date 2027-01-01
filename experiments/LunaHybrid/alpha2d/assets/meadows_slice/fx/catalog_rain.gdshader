shader_type canvas_item;
#include "res://alpha2d/assets/meadows_slice/fx/hack_distortion_uv.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/characters/fauna_coat.gdshaderinc"
uniform vec4 ink = vec4(1.0,0.44,0.76,1.0);
uniform float print_y = 1.0;
uniform float reveal_y = 2.0;
void fragment() {
	vec2 native_sample_uv = UV;
	vec4 native_sample_bounds = vec4(0.0,0.0,1.0,1.0);
	#include "res://alpha2d/assets/meadows_slice/fx/native_source_sampling.gdshaderinc"
	vec4 texel = native_color;
	// A single texture, clip and alpha: no second sprite contour under the ink.
	float printed = smoothstep(print_y-.004, print_y+.004, UV.y);
	float reveal = smoothstep(reveal_y-.012, reveal_y+.012, UV.y);
	COLOR = vec4(mix(ink.rgb, coated(texel.rgb, UV), reveal), texel.a * printed);
	COLOR = hack_blocks(COLOR, native_sample_uv, native_sample_bounds);
}
