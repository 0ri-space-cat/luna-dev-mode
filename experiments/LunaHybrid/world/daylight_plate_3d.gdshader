shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D plate : source_color, filter_linear, repeat_disable;
#include "res://world/daylight_palette_3d.gdshaderinc"
void fragment(){ALBEDO=world_daylight_grade(texture(plate,UV).rgb);}
