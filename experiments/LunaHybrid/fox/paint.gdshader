shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://rendering/underlayer_actor_palette_3d.gdshaderinc"

varying vec3 world_n;
varying vec3 base;
varying float fur;
varying float height;
uniform vec4 fur_from : source_color = vec4(1.,.86,.66,1.);
uniform vec4 fur_to : source_color = vec4(1.,.86,.66,1.);
uniform float recolor_strength = 0.0;
uniform float previous_strength = 0.0;
uniform float wave = 1.0;
uniform float ground_y = 0.0;
uniform float height_scale = 1.0;
// Independent temporary on-fire tint; zero for all ordinary sculpts.
uniform float burn_tint = 0.0;
void vertex() {
 world_n = MODEL_NORMAL_MATRIX * NORMAL;
 base = COLOR.rgb;
 fur = UV.y;
 height = (MODEL_MATRIX * vec4(VERTEX,1.)).y;
}
#include "res://rendering/toon_style_3d.gdshaderinc"
#include "res://rendering/wand_hack_feedback_3d.gdshaderinc"
#include "res://rendering/pink_rain_mix_3d.gdshaderinc"
void fragment() {
 vec3 n=normalize(world_n);
 vec3 luma=vec3(.2126,.7152,.0722);
 float h=clamp((height-ground_y)/max(.01,2.1*height_scale),0.,1.);
 float fill=smoothstep(1.0-wave*1.17,1.10-wave*1.17,h);
 vec3 a=fur_from.rgb/max(.05,dot(fur_from.rgb,luma));
 vec3 b=fur_to.rgb/max(.05,dot(fur_to.rgb,luma));
 vec3 from=clamp(a*dot(base,luma),vec3(0.),vec3(1.));
 vec3 to=clamp(b*dot(base,luma),vec3(0.),vec3(1.));
 vec3 local_base=mix(mix(base,from,fur*previous_strength),mix(base,to,fur*recolor_strength),fill);
 float d=luna_toon_key(n);
 // The fox retains its warmer and differently spaced cel bands.
 vec3 shade=luna_toon_ramp(local_base,d,vec2(-.26,-.04),vec2(.50,.70),
  vec3(.71,.61,.76),vec3(.016,.006,.02),vec3(1.03,1.025,1.04),vec3(.008,.006,.01));
 vec3 final_color=mix(shade,local_base,1.-UV.x);
 vec3 ember_tint=vec3(1.0,final_color.g*.46+.10,final_color.b*.49+.09);
 ALBEDO=mix(final_color,ember_tint,clamp(burn_tint*fur*.22,0.,.22));

 ALBEDO*=daylight_ambient;
 ALBEDO=luna_hack_wash(ALBEDO,FRAGCOORD.xy);
 ALBEDO=luna_rain_mix(ALBEDO,SCREEN_UV);
 ALBEDO=underlayer_fill(ALBEDO,NORMAL);
}
