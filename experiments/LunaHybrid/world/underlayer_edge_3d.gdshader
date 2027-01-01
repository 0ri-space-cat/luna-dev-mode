shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform vec4 ink : source_color=vec4(.26,.86,.92,1.0);
varying float across;
void vertex(){
 vec4 p=MODELVIEW_MATRIX*vec4(VERTEX,1.0);
 vec3 tangent=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
 vec2 normal=vec2(-tangent.y,tangent.x);
 float length_xy=length(normal);
 if(length_xy>.0001) normal/=length_xy;
 float px_per_m=max(1.0,abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y*.5);
 p.xy+=normal*UV.x*1.65/px_per_m;
 p.z+=.012;POSITION=PROJECTION_MATRIX*p;
 across=UV.x;
}
void fragment(){ALBEDO=ink.rgb;ALPHA=(1.0-smoothstep(.22,1.0,abs(across)))*.95;}
