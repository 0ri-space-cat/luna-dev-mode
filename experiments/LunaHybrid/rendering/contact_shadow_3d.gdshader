shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform vec3 ink : source_color = vec3(.12,.19,.09);
uniform float strength = .28;
uniform float core = .15;
void fragment() {
	float r = length((UV - vec2(.5))*2.0);
	ALBEDO = ink;
	ALPHA = strength * (1.0-smoothstep(core,1.0,r));
}
