shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://cat/sdf_cat_deform.gdshaderinc"
// Independent offscreen light-space mask. Red is visibility/opacity,
// green is occluder world height. No colour passes from the game art.
uniform float amount=1.0;
uniform bool cat_skin=false;
varying float height_value;
void vertex(){
 if(cat_skin) VERTEX=cat_deform(VERTEX);
 height_value=(MODEL_MATRIX*vec4(VERTEX,1.)).y;
}
void fragment(){
 ALBEDO=vec3(amount,clamp((height_value+4.)/12.,0.,1.),0.);
}
