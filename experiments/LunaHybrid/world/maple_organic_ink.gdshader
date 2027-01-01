shader_type spatial;
render_mode unshaded,cull_front,shadows_disabled,fog_disabled;
#include "res://rendering/underlayer_actor_palette_3d.gdshaderinc"
uniform float outline_scale:hint_range(0.5,1.0)=.75;
uniform vec4 ink : source_color=vec4(.035,.18,.20,1.);
#include "res://rendering/toon_style_3d.gdshaderinc"
void vertex(){
 vec4 p=MODELVIEW_MATRIX*vec4(VERTEX,1.);
 vec3 n=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
 float px=luna_toon_pixels_per_metre(VIEWPORT_SIZE.y,PROJECTION_MATRIX[1][1]);
 float stroke=underlayer_width(luna_toon_ink_px(px,.021,1.6,3.8)*outline_scale);
 p.xy+=n.xy*stroke/px;
 p.z-=.022;
 POSITION=PROJECTION_MATRIX*p;
}
void fragment(){ALBEDO=underlayer_line(ink.rgb*daylight_ambient);}
