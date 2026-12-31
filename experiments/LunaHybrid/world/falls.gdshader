shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D frames : source_color, filter_linear, repeat_disable;
uniform vec2 cell_size = vec2(133.0,139.0);
uniform float phase = 0.0;
#include "res://world/daylight_palette_3d.gdshaderinc"
void fragment() {
	vec2 cell = vec2(mod(floor(phase),4.0), floor(mod(floor(phase),12.0)/4.0));
	vec2 local = clamp(UV,vec2(.5)/cell_size,vec2(1.)-vec2(.5)/cell_size);
	ALBEDO = texture(frames,(cell+local)/vec2(4.,3.)).rgb;
	vec2 edge=min(UV,1.-UV)*cell_size;
	ALPHA = smoothstep(.5,5.,min(edge.x,edge.y));

 ALBEDO=world_daylight_grade(ALBEDO);
}
