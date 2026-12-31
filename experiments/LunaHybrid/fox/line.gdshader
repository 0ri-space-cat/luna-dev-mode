shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform float hack_highlight : hint_range(0.0,1.0) = 0.0;
#include "res://rendering/toon_style_3d.gdshaderinc"
#include "res://rendering/wand_hack_feedback_3d.gdshaderinc"
void vertex(){
 vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
 vec4 pos = MODELVIEW_MATRIX * vec4(VERTEX,1.);
 float pixels_per_m = luna_toon_pixels_per_metre(VIEWPORT_SIZE.y,PROJECTION_MATRIX[1][1]);
 float pixels = luna_toon_ink_px(pixels_per_m,.016,1.10,2.0);
 pos.xy += n.xy * ((pixels+hack_highlight*2.1) / pixels_per_m) * UV.x;
 pos.z -= .028;
 POSITION = PROJECTION_MATRIX*pos;
}
void fragment(){
 if(UV.x<.025){discard;}
 ALBEDO=vec3(.17,.088,.207);

 ALBEDO*=daylight_ambient;
 ALBEDO=mix(ALBEDO,luna_hack_rainbow(FRAGCOORD.xy,TIME),hack_highlight);
}
