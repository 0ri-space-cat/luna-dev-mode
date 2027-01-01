shader_type spatial;
uniform float outline_scale : hint_range(0.5,1.0) = 0.75;
render_mode unshaded,cull_front,fog_disabled,shadows_disabled;
#include "res://rendering/underlayer_actor_palette_3d.gdshaderinc"
#include "res://cat/sdf_cat_deform.gdshaderinc"
#include "res://rendering/toon_style_3d.gdshaderinc"
#include "res://rendering/pink_rain_mix_3d.gdshaderinc"
uniform bool portrait_mask=false;
// Exact author-approved fauna stroke: same dark plum, same metric width
// and same 1.10–2.0 screen-pixel clamp as fox/line.gdshader.
void vertex(){
 vec3 n=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
 vec4 pos=MODELVIEW_MATRIX*vec4(cat_deform(VERTEX),1.);
 float ppm=luna_toon_pixels_per_metre(VIEWPORT_SIZE.y,PROJECTION_MATRIX[1][1]);
 float pixels=luna_toon_ink_px(ppm,.016,1.10,2.0);
 pixels = underlayer_width(pixels * outline_scale);
 pos.xy+=n.xy*(pixels/ppm);
 pos.z-=.028;
 POSITION=PROJECTION_MATRIX*pos;
}
void fragment(){
 ALBEDO=vec3(.17,.088,.207)*daylight_ambient;
 ALBEDO=luna_rain_mix(ALBEDO,SCREEN_UV);
 ALBEDO=underlayer_line(ALBEDO);
 if(portrait_mask){ALBEDO=vec3(0.);}
}
