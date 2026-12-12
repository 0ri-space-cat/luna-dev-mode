shader_type canvas_item;
render_mode unshaded;
#include "res://assets/meadows_slice/fx/prism_aperture.gdshaderinc"

uniform sampler2D pane_art : source_color, filter_linear, repeat_disable;
uniform sampler2D pane_window : filter_linear, repeat_disable;
uniform float lens_strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 uv = prism_asset_uv(SCREEN_UV, 1.0 / SCREEN_PIXEL_SIZE);
	vec4 art = texture(pane_art, uv);
	float interior = texture(pane_window, uv).a;
	// Keep the generated faces, pink stripe and cyan refraction. Inside the
	// optical face only, let the landscape through more than the white glints.
	float glint = smoothstep(0.75, 0.92, min(art.r, min(art.g, art.b)));
	float transmission = mix(0.14, 0.72, glint);
	float opacity = art.a * mix(1.0, transmission, interior);
	COLOR = vec4(art.rgb, opacity * prism_asset_bounds(uv) * lens_strength);
}
