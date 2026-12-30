shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
void fragment(){
	ALBEDO=vec3(.113,.342,.351);
	ALPHA=.31*(1.-smoothstep(.77,1.,UV.x));
}
