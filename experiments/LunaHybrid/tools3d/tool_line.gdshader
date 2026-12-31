shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform float hack_highlight : hint_range(0.0,1.0) = 0.0;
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
 float minimum = mix(.24, .82, smoothstep(.00065, .0025, width));
 float pixels = luna_toon_ink_px(ppm, width, minimum, 2.);
 pos.xy += n.xy * (pixels+hack_highlight*1.7) / ppm;
 pos.z += offset.z;
 POSITION = PROJECTION_MATRIX * pos;
}
void fragment(){ ALBEDO=vec3(.17,.088,.207);
 ALBEDO*=daylight_ambient;
 ALBEDO=mix(ALBEDO,luna_hack_rainbow(FRAGCOORD.xy,TIME),hack_highlight);
}
