shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float tick=0.0;
uniform bool noise_enabled=true;
uniform vec2 pixel_extent=vec2(70.,197.);
varying vec4 ink;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void vertex(){ink=COLOR;}
void fragment(){
 float cel=floor(tick*15.);
 vec2 frame=vec2(hash(vec2(cel,173.1)),hash(vec2(cel,41.7)))*1733.;
 vec2 cell=floor(UV*pixel_extent/2.5);
 float grain=.73+floor(hash(cell+frame)*6.)*.054;
 ALBEDO=noise_enabled?vec3(grain)*ink.rgb:ink.rgb;
}
