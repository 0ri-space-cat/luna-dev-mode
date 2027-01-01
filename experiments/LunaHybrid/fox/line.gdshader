shader_type spatial;
uniform float outline_scale : hint_range(0.5,1.0) = 0.75;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
#include "res://rendering/underlayer_actor_palette_3d.gdshaderinc"
#include "res://rendering/toon_style_3d.gdshaderinc"
#include "res://rendering/wand_hack_feedback_3d.gdshaderinc"
#include "res://rendering/pink_rain_mix_3d.gdshaderinc"
void vertex(){
 vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
 vec4 pos = MODELVIEW_MATRIX * vec4(VERTEX,1.);
 float pixels_per_m = luna_toon_pixels_per_metre(VIEWPORT_SIZE.y,PROJECTION_MATRIX[1][1]);
 float pixels = luna_toon_ink_px(pixels_per_m,.016,1.10,2.0);
 pixels = underlayer_width(pixels * outline_scale);
 pos.xy += n.xy * (pixels / pixels_per_m) * UV.x;
 pos.z -= .028;
 POSITION = PROJECTION_MATRIX*pos;
}
void fragment(){
 if(UV.x<.025){discard;}
 ALBEDO=vec3(.17,.088,.207);

 ALBEDO*=daylight_ambient;
 ALBEDO=luna_rain_mix(ALBEDO,SCREEN_UV);
 ALBEDO=underlayer_line(ALBEDO);
}
