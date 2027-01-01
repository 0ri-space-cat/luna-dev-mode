shader_type canvas_item;
#include "res://alpha2d/assets/meadows_slice/fx/pink_rain_mix.gdshaderinc"

void fragment() {
	COLOR.rgb = rain_mix(COLOR.rgb, UV);
}
