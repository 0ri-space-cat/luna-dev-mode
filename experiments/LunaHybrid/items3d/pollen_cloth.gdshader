shader_type spatial;
render_mode unshaded,cull_back,fog_disabled;
varying vec3 local_p;
varying vec3 world_n;
void vertex(){local_p=VERTEX;world_n=MODEL_NORMAL_MATRIX*NORMAL;}
#include "res://rendering/toon_style_3d.gdshaderinc"
#include "res://rendering/wand_hack_feedback_3d.gdshaderinc"
// Analytic five-point embroidery, local-space pigment on the fabric.
float star(vec2 p){
 p.y=-p.y;float a=atan(p.x,p.y);float sector=3.14159265*.4;
 float q=abs(mod(a+sector*.5,sector)-sector*.5);float lim=mix(.035,.015,q/(sector*.5));
 return length(p)-lim;
}
void fragment(){
 float d=luna_toon_key(normalize(world_n));
 vec3 base=vec3(.75,.57,.90);
 if(abs(local_p.z)>.025){
  vec2 p=vec2(local_p.x,local_p.y+.039);
  float mark=star(p);float border=1.-smoothstep(.0008,.002,mark);float fill=1.-smoothstep(-.0015,-.0001,mark);
  base=mix(base,vec3(.36,.21,.43),border);base=mix(base,vec3(1.,.89,.59),fill);
  float dot_left=1.-smoothstep(.003,.0045,length(p-vec2(-.052,.012)));float dot_right=1.-smoothstep(.003,.0045,length(p-vec2(.052,.012)));
  base=mix(base,vec3(.98,.89,1.),max(dot_left,dot_right));
 }
 vec3 col=luna_toon_ramp(base,d,vec2(-.22,-.01),vec2(.48,.67),vec3(.69,.60,.77),vec3(.012,.006,.02),vec3(1.05,1.04,1.06),vec3(.008,.003,.008));
 ALBEDO=luna_hack_wash(col*daylight_ambient,FRAGCOORD.xy);
}
