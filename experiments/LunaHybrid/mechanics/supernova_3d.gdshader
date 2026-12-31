shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;
uniform float progress=0.;
varying vec3 local_pos;
void vertex(){local_pos=VERTEX;}
void fragment(){
 float shine=smoothstep(-.023,.019,local_pos.y);
 float rim=smoothstep(.974,.999,length(local_pos.xz));
 vec3 ink=vec3(.74,.26,.54);
 vec3 peach=vec3(1.,.53,.28);
 vec3 gold=vec3(1.,.98,.77);
 ALBEDO=mix(mix(peach,gold,shine),ink,rim*.68);
 ALPHA=.98*(1.-smoothstep(.36,1.,progress));
}
