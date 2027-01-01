shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled, blend_mix, depth_draw_never;
// A second draw of the exact posed mesh, not a second model or physics
// body. Render behind its own opaque paint; only the displaced silhouette
// is visible, and nearer world geometry still depth-occludes it.
#include "res://cat/sdf_cat_deform.gdshaderinc"
uniform vec2 registration_px=vec2(0.);
uniform vec3 register_color=vec3(.78,.20,.92);
uniform float register_opacity : hint_range(0.,1.)=0.;
void vertex(){
 vec4 pos=MODELVIEW_MATRIX*vec4(cat_deform(VERTEX),1.);
 float ppm=max(.001,.5*VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]));
 pos.xy+=vec2(registration_px.x,-registration_px.y)/ppm;
 pos.z-=.042;
 POSITION=PROJECTION_MATRIX*pos;
}
void fragment(){
 ALBEDO=register_color;
 ALPHA=register_opacity;
}
