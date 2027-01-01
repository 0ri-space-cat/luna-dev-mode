shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,blend_mix;
uniform vec4 ink:source_color=vec4(.33,.90,.96,1.0);
void fragment(){
 float u=UV.x,t=UV.y;
 float edge=1.0-smoothstep(.018,.035,min(u,1.0-u));
 float filaments=pow(.5+.5*cos(u*30.0+sin(t*12.0-TIME*2.7)*.29),6.0);
 float stream=.24+.76*(.5+.5*sin(t*34.0-TIME*9.0+u*5.0));
 float foam=smoothstep(.87,.98,t)*pow(.5+.5*sin(u*49.0+TIME*4.3),7.0);
 float bright=max(edge,max(filaments*(.55+.45*stream),foam*.8));
 ALBEDO=mix(vec3(.045,.31,.40),ink.rgb,bright);
 ALPHA=.46+bright*.48;
}
