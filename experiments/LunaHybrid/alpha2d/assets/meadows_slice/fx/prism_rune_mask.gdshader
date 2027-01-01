shader_type canvas_item;
render_mode unshaded;
#include "res://alpha2d/assets/meadows_slice/fx/prism_aperture.gdshaderinc"

uniform sampler2D pane_window : filter_linear, repeat_disable;

void fragment() {
	vec2 uv = prism_asset_uv(SCREEN_UV, 1.0 / SCREEN_PIXEL_SIZE);
	COLOR.a *= texture(pane_window, uv).a * prism_asset_bounds(uv);
}
