shader_type canvas_item;
#include "res://assets/meadows_slice/characters/fauna_coat.gdshaderinc"
uniform vec4 ink = vec4(1.0,0.44,0.76,1.0);
uniform float print_y = 1.0;
uniform float reveal_y = 2.0;
void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	// A single texture, clip and alpha: no second sprite contour under the ink.
	float printed = smoothstep(print_y-.004, print_y+.004, UV.y);
	float reveal = smoothstep(reveal_y-.012, reveal_y+.012, UV.y);
	COLOR = vec4(mix(ink.rgb, coated(texel.rgb, UV), reveal), texel.a * printed);
}
