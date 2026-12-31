shader_type spatial;
render_mode unshaded,cull_front,shadows_disabled;
void vertex(){
	vec4 view=MODELVIEW_MATRIX*vec4(VERTEX,1.);
	vec3 n=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
	float px=.5*VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]);
	view.xy+=n.xy*1.25/max(px,1.);
	view.z-=.018;
	POSITION=PROJECTION_MATRIX*view;
}
void fragment(){ALBEDO=vec3(.33,.096,.222);}
