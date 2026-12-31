shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
uniform vec4 ink : source_color = vec4(.8,.5,.75,1.);
uniform vec4 tint : source_color = vec4(1.);
uniform float recolor_strength = 0.0;
uniform bool use_vertex_ink = false;
varying vec3 world_n;
varying vec3 vertex_ink;
void vertex(){ world_n=MODEL_NORMAL_MATRIX*NORMAL; vertex_ink=COLOR.rgb; }
#include "res://rendering/toon_style_3d.gdshaderinc"
#include "res://rendering/wand_hack_feedback_3d.gdshaderinc"
void fragment(){
 vec3 original=use_vertex_ink ? vertex_ink : ink.rgb;
 vec3 base=mix(original, original*tint.rgb,recolor_strength);
 float d=luna_toon_key(normalize(world_n));
 // Keep the existing prop-specific shadow and highlight palette.
 vec3 shade=luna_toon_ramp(base,d,vec2(-.22,-.01),vec2(.48,.67),
  vec3(.69,.60,.77),vec3(.012,.006,.02),vec3(1.05,1.04,1.06),vec3(.008,.003,.008));
 ALBEDO=shade;

 ALBEDO*=daylight_ambient;
 ALBEDO=luna_hack_wash(ALBEDO,FRAGCOORD.xy);
}
