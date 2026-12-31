shader_type spatial;
render_mode unshaded, cull_front, depth_prepass_alpha, shadows_disabled, fog_disabled;
uniform bool clip_enabled=true;
uniform vec3 stop_point;
uniform vec3 start_point;
uniform vec3 forward_axis=vec3(1.,0.,0.);
uniform float opacity : hint_range(0.,1.)=1.;
uniform float stroke_px=1.15;
varying vec3 world_p;
void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec4 p=MODELVIEW_MATRIX*vec4(VERTEX,1.);
	vec3 n=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
	float px=.5*VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]);
	p.xy+=n.xy*stroke_px/max(px,.001);
	p.z-=.008;
	POSITION=PROJECTION_MATRIX*p;
}
void fragment(){
	if(clip_enabled && (dot(world_p-stop_point,forward_axis)>.006 || dot(world_p-start_point,forward_axis)<-.012))discard;
	ALBEDO=vec3(.20,.46,.64);
	ALPHA=opacity;
}
