shader_type canvas_item;

#include "res://alpha2d/assets/meadows_slice/characters/fox/motion_uv.gdshaderinc"

#include "res://alpha2d/assets/meadows_slice/characters/fox/idle_eyelids.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/characters/fauna_coat.gdshaderinc"
uniform float tail_phase = 0.0;
uniform float tail_amount = 0.62;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 uv = meadow_fox_motion_uv(UV, tail_phase, tail_amount, 0.0);
	vec4 base = texture(TEXTURE, uv);
	base.rgb = fox_eyelid_color(base.rgb, uv, TEXTURE_PIXEL_SIZE);
	base.rgb = coated(base.rgb, uv);
	COLOR = base * tint;
}
