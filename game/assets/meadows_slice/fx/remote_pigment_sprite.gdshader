shader_type canvas_item;
#include "res://assets/meadows_slice/fx/remote_pigment.gdshaderinc"
#include "res://assets/meadows_slice/fx/pink_rain_mix.gdshaderinc"
void fragment() {
	COLOR.rgb = rain_mix(remote_pigment(COLOR.rgb), UV);
}
