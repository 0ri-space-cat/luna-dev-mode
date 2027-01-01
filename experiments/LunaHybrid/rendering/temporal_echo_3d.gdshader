shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled, blend_mix, depth_draw_always;
// Original F6 temporal silhouettes, drawn from the actual posed 3D mesh.
uniform vec4 echo_tint : source_color=vec4(.70,.87,1.,1.);
void fragment(){ ALBEDO=echo_tint.rgb; ALPHA=echo_tint.a; }
