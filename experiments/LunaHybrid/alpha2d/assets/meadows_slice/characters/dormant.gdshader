shader_type canvas_item;
#include "res://alpha2d/assets/meadows_slice/fx/pink_rain_mix.gdshaderinc"

uniform float dormant : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float luma = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(COLOR.rgb, vec3(luma), dormant);
	COLOR.rgb = rain_mix(COLOR.rgb, UV);
}
