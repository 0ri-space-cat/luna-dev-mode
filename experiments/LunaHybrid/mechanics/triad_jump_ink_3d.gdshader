shader_type spatial;
render_mode unshaded,cull_front,shadows_disabled,depth_draw_never,blend_mix;
uniform float presence=1.;
uniform vec3 ink : source_color=vec3(.22,.15,.19);
void vertex(){
 vec4 v=MODELVIEW_MATRIX*vec4(VERTEX,1.);
 vec3 n=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
 float px=.5*VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]);
 v.xy+=n.xy*1.05/max(px,1.);
 v.z-=.012;
 POSITION=PROJECTION_MATRIX*v;
}
void fragment(){ALBEDO=ink;ALPHA=presence;}
