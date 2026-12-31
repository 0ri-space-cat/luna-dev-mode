shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform float stroke = .005;
void vertex(){VERTEX+=NORMAL*stroke;}
uniform vec3 daylight_ambient=vec3(1.0);
void fragment(){ ALBEDO=vec3(.17,.088,.207);
 ALBEDO*=daylight_ambient;
}
