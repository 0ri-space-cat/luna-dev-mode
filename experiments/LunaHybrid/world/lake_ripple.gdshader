shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
uniform float time_value=0.;
void fragment(){
 vec2 p=(UV-vec2(.5))*2.;
 float d=length(p);
 float pulse=fract(time_value*.8);
 float ring=(1.-smoothstep(.035,.075,abs(d-(.40+pulse*.46))))*(1.-pulse)*.65;
 float contact=(1.-smoothstep(.035,.075,abs(d-.35)))*.46;
 float near_contact=(1.-smoothstep(.0,.38,d))*.16;
 ALBEDO=vec3(.62,.95,1.);
 ALPHA=max(max(ring,contact),near_contact);
}
