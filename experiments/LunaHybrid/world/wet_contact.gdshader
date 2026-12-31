shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
uniform float time_value=0.;
uniform vec3 daylight_ambient=vec3(1.0);
void fragment() {
	vec2 p=(UV-vec2(.5))*2.;
	float d=length(p);
	float pulse=fract(time_value*1.35);
	float radius=.38+pulse*.44;
	float width=.026+pulse*.016;
	float ring=(1.-smoothstep(width,width+.035,abs(d-radius)))*(1.-pulse)*.65;
	float small=(1.-smoothstep(.028,.055,abs(d-.29)))*.38;
	float broken=.73+.27*cos(atan(p.y,p.x)*4.+time_value*2.);
	ALBEDO=vec3(.76,.97,1.);
	ALPHA=max(ring,small)*broken*smoothstep(.15,.24,d);

 ALBEDO*=daylight_ambient;
}
