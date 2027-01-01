shader_type canvas_item;
render_mode unshaded;
#include "res://alpha2d/assets/meadows_slice/fx/prism_aperture.gdshaderinc"

uniform sampler2D pane_art : source_color, filter_linear, repeat_disable;
uniform sampler2D pane_window : filter_linear, repeat_disable;
uniform float lens_strength : hint_range(0.0, 1.0) = 1.0;

// Approved Meadow Prism swatch 06 from the first six-color F6 comparison.
uniform vec4 glass_tint : source_color = vec4(0.4627451, 0.7764706, 0.9686275, 1.0); // #76C6F7
uniform float tint_depth : hint_range(0.0, 0.7) = 0.46;
uniform vec4 soft_outline : source_color = vec4(0.4078431, 0.4078431, 0.6156863, 1.0); // #68689D

void fragment() {
	vec2 uv = prism_asset_uv(SCREEN_UV, 1.0 / SCREEN_PIXEL_SIZE);
	vec4 art = texture(pane_art, uv);
	float interior = texture(pane_window, uv).a;
	// Keep the generated faces, pink stripe and cyan refraction. Inside the
	// optical face only, let the landscape through more than the white glints.
	float glint = smoothstep(0.75, 0.92, min(art.r, min(art.g, art.b)));
	float transmission = mix(tint_depth, 0.70, glint);
	float ink = (1.0 - smoothstep(0.29, 0.49, max(art.r, max(art.g, art.b)))) * (1.0 - interior);
	vec3 rgb = mix(art.rgb, soft_outline.rgb, ink * 0.67);
	rgb = mix(rgb, glass_tint.rgb, interior * (1.0 - glint) * 0.83);
	float opacity = art.a * mix(1.0, transmission, interior);
	COLOR = vec4(rgb, opacity * prism_asset_bounds(uv) * lens_strength);
}
