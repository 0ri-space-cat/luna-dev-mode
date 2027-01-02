shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_mix;
uniform float progress : hint_range(0.0,1.0)=0.0;
uniform float body_center=0.0;
uniform float body_height=1.0;
varying float world_y;
void vertex(){world_y=(MODEL_MATRIX*vec4(VERTEX,1.0)).y;}
void fragment(){
 float normalized_y=clamp(.5+(world_y-body_center)/max(body_height,.001),0.,1.);
 float fade=1.0-smoothstep(.08,1.0,progress);
 float sweep=1.0-smoothstep(0.0,.48,abs(normalized_y-progress));
 ALBEDO=vec3(.50,.88,1.0);
 ALPHA=fade*(.22+.24*sweep);
}
