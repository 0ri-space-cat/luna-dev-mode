shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float height = 0.0;
void fragment(){
	vec2 p=(UV-.5)*2.;
	float r=length(p);
	ALBEDO=vec3(.16,.27,.12);
	ALPHA=(1.-smoothstep(.20,1.0,r))*.45/(1.+height*.9);
}
