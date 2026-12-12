shader_type canvas_item;
render_mode unshaded;
#include "res://assets/meadows_slice/fx/prism_aperture.gdshaderinc"

uniform sampler2D pane_art : source_color, filter_linear, repeat_disable;
uniform float lens_strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 uv = prism_asset_uv(SCREEN_UV, 1.0 / SCREEN_PIXEL_SIZE);
	vec4 art = texture(pane_art, uv);
	COLOR = vec4(art.rgb, art.a * prism_asset_bounds(uv) * lens_strength);
}
