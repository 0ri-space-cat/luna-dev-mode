shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;
uniform float progress=0.;
varying vec3 local_pos;
void vertex(){local_pos=VERTEX;}
void fragment(){
 float shine=smoothstep(-.045,.060,local_pos.y);
 float rim=smoothstep(.954,.995,length(local_pos.xz));
 vec3 ink=vec3(.62,.27,.25);
 vec3 peach=vec3(1.,.53,.20);
 vec3 gold=vec3(1.,.97,.70);
 ALBEDO=mix(mix(peach,gold,shine),ink,rim*.68);
 ALPHA=.98*(1.-smoothstep(.15,1.,progress));
}
