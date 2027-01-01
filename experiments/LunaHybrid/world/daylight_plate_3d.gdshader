shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D plate : source_color, filter_linear, repeat_disable;
#include "res://world/daylight_palette_3d.gdshaderinc"
#include "res://world/local_glow_3d.gdshaderinc"
void fragment(){vec3 base=texture(plate,UV).rgb;ALBEDO=local_glow_meadow(world_daylight_grade(base),base,local_glow_rect.xy+UV*local_glow_rect.zw);}
