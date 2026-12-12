shader_type canvas_item;
render_mode unshaded;
#include "res://assets/meadows_slice/fx/prism_aperture.gdshaderinc"

void fragment() {
	COLOR.a *= prism_aperture(prism_edges(SCREEN_UV, 1.0 / SCREEN_PIXEL_SIZE));
}
