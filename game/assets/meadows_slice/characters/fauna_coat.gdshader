shader_type canvas_item;
#include "res://assets/meadows_slice/characters/fauna_coat.gdshaderinc"
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	texel.rgb = coated(texel.rgb, UV);
	COLOR = texel * tint;
}
