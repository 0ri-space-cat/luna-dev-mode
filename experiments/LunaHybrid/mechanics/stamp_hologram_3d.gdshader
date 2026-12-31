shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled, depth_draw_never;
void vertex(){
 vec3 n=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
 vec4 p=MODELVIEW_MATRIX*vec4(VERTEX,1.);
 float pixels_per_m=.5*VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]);
 p.xy+=n.xy*(4.4/pixels_per_m)*max(.25,UV.x);
 p.z-=.055;
 POSITION=PROJECTION_MATRIX*p;
}
void fragment(){
 if(UV.x<.025) discard;
 ALBEDO=vec3(.91,.995,1.);
}
