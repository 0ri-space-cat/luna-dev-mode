shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
uniform vec4 base_color : source_color = vec4(0.026,0.10,0.16,1.0);
uniform vec4 grid_color : source_color = vec4(0.12,0.65,0.72,1.0);
uniform float grid_strength = 0.5;
uniform float surface_alpha = 1.0;
varying vec3 world_pos;
varying vec3 world_normal;
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
float grid(vec2 coord){vec2 s=coord*1.35;vec2 d=abs(fract(s-0.5)-0.5);vec2 aa=max(fwidth(s),vec2(0.001));return 1.0-min(min(d.x/aa.x,d.y/aa.y),1.0);}
void fragment(){
 vec3 n=abs(normalize(world_normal));
 float g=grid(world_pos.yz)*n.x+grid(world_pos.xz)*n.y+grid(world_pos.xy)*n.z;
 ALBEDO=mix(base_color.rgb,grid_color.rgb,clamp(g*grid_strength,0.0,1.0));
 ALPHA=surface_alpha;
}
