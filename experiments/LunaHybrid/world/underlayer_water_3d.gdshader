shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
varying vec3 world_pos;
uniform bool physical_shore=false;
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 float ripple=sin(world_pos.z*18.0+sin(world_pos.x*3.0)*.8-TIME*1.7);
 float pulse=smoothstep(.82,.99,ripple)*0.42;
 float shore=physical_shore?(1.0-smoothstep(.018,.11,UV.y))*.75:0.0;
 float glow=max(pulse,shore);
 ALBEDO=mix(vec3(.015,.18,.27),vec3(.22,.80,.89),glow);
 ALPHA=.33+glow*.52;
}
