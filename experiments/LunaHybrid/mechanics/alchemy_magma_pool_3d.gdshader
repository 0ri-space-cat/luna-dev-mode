shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;
uniform float time_value=0.;
uniform vec3 daylight_ambient=vec3(1.);
varying vec2 local_xz;
varying vec3 pigment;
void vertex(){local_xz=VERTEX.xz;pigment=COLOR.rgb;}
void fragment(){
 vec2 p=local_xz/vec2(.401,.363);
 // Several slow broad molten cells, no noisy pixel outlines or raster.
 float flow=sin(p.x*7.0+p.y*2.7+time_value*2.6)+sin(p.y*8.2-p.x*2.8-time_value*1.9);
 float center=1.-smoothstep(.48,.98,max(abs(p.x),abs(p.y)));
 float seam=smoothstep(.15,.55,flow);
 vec3 gold=mix(vec3(.99,.48,.19),vec3(1.,.84,.37),seam);
 ALBEDO=mix(pigment,gold,center*.62)*daylight_ambient;
}
