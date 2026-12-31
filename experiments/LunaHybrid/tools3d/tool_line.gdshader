shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform float stroke = .005;
void vertex(){VERTEX+=NORMAL*stroke;}
#include "res://rendering/toon_style_3d.gdshaderinc"
void fragment(){ ALBEDO=vec3(.17,.088,.207);
 ALBEDO*=daylight_ambient;
}
