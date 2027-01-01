shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform float stroke = .005;
#include "res://rendering/toon_style_3d.gdshaderinc"
#include "res://rendering/wand_hack_feedback_3d.gdshaderinc"
void vertex(){
 vec4 pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.);
 vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
 float ppm = max(.001, luna_toon_pixels_per_metre(VIEWPORT_SIZE.y, PROJECTION_MATRIX[1][1]));
 // Object-space ink includes the mesh scale (even nonuniform ellipsoids).
 // Preserve thin internal details while keeping silhouettes legible in hand.
 vec3 offset = mat3(MODELVIEW_MATRIX) * (NORMAL * stroke);
 float width = length(offset);
 float minimum = mix(.82,2.0,smoothstep(.00055,.003,width));
 float pixels = luna_toon_ink_px(ppm,width*2.20,minimum,4.6)*.75;
 pos.xy += n.xy * pixels / ppm;
 pos.z += offset.z;
 POSITION = PROJECTION_MATRIX * pos;
}
void fragment(){ ALBEDO=vec3(.155,.047,.155);
 ALBEDO*=daylight_ambient;
}
