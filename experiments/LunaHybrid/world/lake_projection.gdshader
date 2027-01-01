shader_type spatial;
 uniform sampler2D plate : source_color, filter_linear;
uniform float world_time=0.0;
render_mode unshaded, cull_disabled;
uniform float movement : hint_range(0.0,1.0) = 1.0;
#include "res://world/local_glow_3d.gdshaderinc"
float shore_edge(float x) {
  // Traced from the bright water/ground transition in the approved plate.
  if (x<0.059) return mix(0.390,0.440,clamp((x-0.000)/0.059,0.0,1.0));
  if (x<0.083) return mix(0.440,0.456,clamp((x-0.059)/0.024,0.0,1.0));
  if (x<0.107) return mix(0.456,0.535,clamp((x-0.083)/0.024,0.0,1.0));
  if (x<0.154) return mix(0.535,0.555,clamp((x-0.107)/0.047,0.0,1.0));
  if (x<0.202) return mix(0.555,0.564,clamp((x-0.154)/0.048,0.0,1.0));
  if (x<0.250) return mix(0.564,0.569,clamp((x-0.202)/0.048,0.0,1.0));
  if (x<0.297) return mix(0.569,0.584,clamp((x-0.250)/0.047,0.0,1.0));
  if (x<0.345) return mix(0.584,0.607,clamp((x-0.297)/0.048,0.0,1.0));
  if (x<0.393) return mix(0.607,0.621,clamp((x-0.345)/0.048,0.0,1.0));
  if (x<0.440) return mix(0.621,0.627,clamp((x-0.393)/0.047,0.0,1.0));
  if (x<0.488) return mix(0.627,0.627,clamp((x-0.440)/0.048,0.0,1.0));
  if (x<0.536) return mix(0.627,0.620,clamp((x-0.488)/0.048,0.0,1.0));
  if (x<0.583) return mix(0.620,0.609,clamp((x-0.536)/0.047,0.0,1.0));
  if (x<0.631) return mix(0.609,0.589,clamp((x-0.583)/0.048,0.0,1.0));
  if (x<0.679) return mix(0.589,0.578,clamp((x-0.631)/0.048,0.0,1.0));
  if (x<0.727) return mix(0.578,0.578,clamp((x-0.679)/0.048,0.0,1.0));
  if (x<0.774) return mix(0.578,0.578,clamp((x-0.727)/0.047,0.0,1.0));
  if (x<0.822) return mix(0.578,0.565,clamp((x-0.774)/0.048,0.0,1.0));
  if (x<0.846) return mix(0.565,0.542,clamp((x-0.822)/0.024,0.0,1.0));
  if (x<0.870) return mix(0.542,0.521,clamp((x-0.846)/0.024,0.0,1.0));
  if (x<0.917) return mix(0.521,0.504,clamp((x-0.870)/0.047,0.0,1.0));
  if (x<0.941) return mix(0.504,0.495,clamp((x-0.917)/0.024,0.0,1.0));
  if (x<0.965) return mix(0.495,0.421,clamp((x-0.941)/0.024,0.0,1.0));
  if (x<1.000) return mix(0.421,0.400,clamp((x-0.965)/0.035,0.0,1.0));
  return .400;
}
float shore(float x) {
  // Preserve the approved interior animation mask.
  if (x<.10) return mix(.39,.52,smoothstep(.00,.10,x));
  if (x<.25) return mix(.52,.565,smoothstep(.10,.25,x));
  if (x<.43) return mix(.565,.628,smoothstep(.25,.43,x));
  if (x<.51) return .628;
  if (x<.66) return mix(.628,.58,smoothstep(.51,.66,x));
  if (x<.80) return mix(.58,.565,smoothstep(.66,.80,x));
  if (x<.90) return mix(.565,.51,smoothstep(.80,.90,x));
  return mix(.51,.42,smoothstep(.90,1.0,x));
}
float wet(vec2 p) {
  return smoothstep(.19,.28,p.y)*(1.0-smoothstep(shore(p.x)-.038,shore(p.x)-.008,p.y))*smoothstep(.055,.105,p.x)*(1.0-smoothstep(.9,.95,p.x));
}
const vec3 TINT=vec3(.08,.72,1.0);

float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p);vec2 u=f*f*(3.0-2.0*f);return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),u.x),mix(hash21(i+vec2(0.,1.)),hash21(i+vec2(1.)),u.x),u.y);}
// 03: softly advected underwater light, 04: living reflections of the cave.
// No travelling surface fronts; only the illuminated near edge gently laps.
void fragment() {
  vec2 p=UV;
  float t=world_time;
  float w=wet(p);
  float reflected=w*smoothstep(.195,.238,p.y)*(1.0-smoothstep(.33,.405,p.y));
  float reflection_wave=sin(p.y*134.0-t*2.35+p.x*8.0)*.0042+sin(p.y*61.0+t*.82)*.0034;
  vec3 original=texture(plate,p).rgb;
  float edge_distance=p.y-shore_edge(p.x);
  float edge_band=1.0-smoothstep(.019,.052,abs(edge_distance));
  float edge_ends=smoothstep(.018,.075,p.x)*(1.0-smoothstep(.925,.982,p.x));
  // Move only the existing cyan water edge, not the dry floor or stone silhouettes.
  float cyan=smoothstep(.12,.40,original.g-original.r)*smoothstep(.42,.78,original.b);
  // Sample both sides of the actual line. A color mask here would pin the
  // bright line in place because the pixels on the ground side cannot move.
  float edge_mask=edge_band*edge_ends;
  float derivative=(shore_edge(clamp(p.x+.004,0.0,1.0))-shore_edge(clamp(p.x-.004,0.0,1.0)))/.008;
  vec2 normal=normalize(vec2(-derivative*.625,1.0));
  float lap=(sin(t*.85+p.x*8.0)*.0048+sin(t*.52-p.x*14.0)*.0011)*edge_mask;
  vec2 shore_motion=vec2(normal.x*.625,normal.y)*lap;
  vec2 q=p+(vec2(reflection_wave*reflected,0.0)+shore_motion)*movement;
  vec3 base=texture(plate,clamp(q,vec2(.0005),vec2(.9995))).rgb;
  float reflection_sheen=.5+.5*sin(p.y*68.0-t*1.25+p.x*3.0);
  vec3 reflected_light=TINT*reflected*(reflection_sheen-.5)*.043;
  vec2 ncoord=p*vec2(5.5,12.0);
  float n=noise2(ncoord+vec2(t*.28,t*.09));
  float m=noise2(ncoord*1.15+vec2(-t*.12,t*.16)+vec2(8.7,3.8));
  float glow=smoothstep(.38,.75,.58*n+.42*m);
  float depth=smoothstep(.22,.6,p.y);
  vec3 underwater_light=vec3(.04,.55,.72)*(glow-.26)*.20*w*(.55+.45*depth);
  // Slowly varying bioluminescence hugs the curved bank instead of drawing a new stripe.
  float edge_light=.5+.5*sin(p.x*8.0-t*.77+noise2(vec2(p.x*4.4,t*.08))*1.6);
  float reflected_edge=edge_ends*cyan*exp(-pow(edge_distance/.050,2.0));
  vec3 shore_light=TINT*reflected_edge*(edge_light-.35)*.067;
  vec3 lit_base=clamp(base+movement*(underwater_light+reflected_light+shore_light),0.0,1.0);
  float illumination=local_glow_at(UV*vec2(1280.,800.));
  ALBEDO=mix(lit_base,clamp(lit_base*vec3(1.32,1.17,.98)+vec3(.055,.025,.005),0.,1.),illumination*.65);
}
