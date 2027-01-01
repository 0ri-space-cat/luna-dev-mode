shader_type spatial;
render_mode unshaded,cull_front,shadows_disabled,fog_disabled;
uniform vec4 ink:source_color=vec4(.19,.83,.88,1.0);
uniform float width_px=1.65;
void vertex(){
 vec4 p=MODELVIEW_MATRIX*vec4(VERTEX,1.0);
 vec3 n=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
 float px_per_m=max(1.0,abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y*.5);
 p.xy+=n.xy*width_px/px_per_m;p.z-=.02;POSITION=PROJECTION_MATRIX*p;
}
void fragment(){ALBEDO=ink.rgb;}
