shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
// Legacy stroke uniform is retained for existing material/tool introspection.
uniform float stroke = .005;
#include "res://rendering/toon_style_3d.gdshaderinc"
#include "res://rendering/item_ink_3d.gdshaderinc"
#include "res://rendering/wand_hack_feedback_3d.gdshaderinc"
void vertex(){
 float ppm=max(.001,luna_toon_pixels_per_metre(VIEWPORT_SIZE.y,PROJECTION_MATRIX[1][1]));
 POSITION=PROJECTION_MATRIX*vec4(luna_item_ink_position(VERTEX,NORMAL,UV2,MODELVIEW_MATRIX,MODELVIEW_NORMAL_MATRIX,ppm,VIEWPORT_SIZE.y),1.);
}
void fragment(){ ALBEDO=LUNA_ITEM_INK_RGB*daylight_ambient; }
