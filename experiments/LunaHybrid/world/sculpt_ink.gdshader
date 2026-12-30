shader_type spatial;
render_mode unshaded,cull_front,shadows_disabled,fog_disabled;
void vertex(){
	vec4 pos=MODELVIEW_MATRIX*vec4(VERTEX,1.);
	vec3 n=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
	float px=.5*VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]);
	float stroke=clamp(px*.022,1.75,3.6)*UV.x;
	pos.xy+=n.xy*stroke/px;
	pos.z-=(.045+.02*(1.-UV.x));
	POSITION=PROJECTION_MATRIX*pos;
}
void fragment(){
	if(UV.x<.025)discard;
	ALBEDO=mix(vec3(.12,.071,.18),vec3(.031,.16,.19),UV.y);
}
