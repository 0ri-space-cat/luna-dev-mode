shader_type canvas_item;
render_mode unshaded;
uniform float movement : hint_range(0.0,1.0) = 1.0;
float shore_edge(float x) {
  // Match the physical bank trace; the outer tips are visual-only.
  if (x<0.060) return mix(0.390,0.450,clamp((x-0.000)/0.060,0.0,1.0));
  if (x<0.090) return mix(0.450,0.510,clamp((x-0.060)/0.030,0.0,1.0));
  if (x<0.140) return mix(0.510,0.550,clamp((x-0.090)/0.050,0.0,1.0));
  if (x<0.250) return mix(0.550,0.565,clamp((x-0.140)/0.110,0.0,1.0));
  if (x<0.330) return mix(0.565,0.600,clamp((x-0.250)/0.080,0.0,1.0));
  if (x<0.400) return mix(0.600,0.625,clamp((x-0.330)/0.070,0.0,1.0));
  if (x<0.500) return mix(0.625,0.627,clamp((x-0.400)/0.100,0.0,1.0));
  if (x<0.600) return mix(0.627,0.610,clamp((x-0.500)/0.100,0.0,1.0));
  if (x<0.650) return mix(0.610,0.583,clamp((x-0.600)/0.050,0.0,1.0));
  if (x<0.720) return mix(0.583,0.580,clamp((x-0.650)/0.070,0.0,1.0));
  if (x<0.800) return mix(0.580,0.570,clamp((x-0.720)/0.080,0.0,1.0));
  if (x<0.840) return mix(0.570,0.530,clamp((x-0.800)/0.040,0.0,1.0));
  if (x<0.900) return mix(0.530,0.510,clamp((x-0.840)/0.060,0.0,1.0));
  if (x<0.960) return mix(0.510,0.480,clamp((x-0.900)/0.060,0.0,1.0));
  if (x<1.000) return mix(0.480,0.430,clamp((x-0.960)/0.040,0.0,1.0));
  return .430;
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
  float t=TIME;
  float w=wet(p);
  float reflected=w*smoothstep(.195,.238,p.y)*(1.0-smoothstep(.33,.405,p.y));
  float reflection_wave=sin(p.y*134.0-t*2.35+p.x*8.0)*.0042+sin(p.y*61.0+t*.82)*.0034;
  vec3 original=texture(TEXTURE,p).rgb;
  float edge_distance=p.y-shore_edge(p.x);
  float edge_band=exp(-pow(edge_distance/.031,2.0));
  float edge_ends=smoothstep(.018,.075,p.x)*(1.0-smoothstep(.925,.982,p.x));
  // Move only the existing cyan water edge, not the dry floor or stone silhouettes.
  float cyan=smoothstep(.12,.40,original.g-original.r)*smoothstep(.42,.78,original.b);
  float edge_mask=edge_band*edge_ends*cyan;
  float lap=(sin(t*.93+p.x*13.0)*.0019+sin(t*.71-p.x*23.0)*.0008)*edge_mask;
  vec2 q=p+vec2(reflection_wave*reflected,lap)*movement;
  vec3 base=texture(TEXTURE,clamp(q,vec2(.0005),vec2(.9995))).rgb;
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
  vec3 shore_light=TINT*reflected_edge*(edge_light-.35)*.095;
  COLOR = vec4(clamp(base+movement*(underwater_light+reflected_light+shore_light),0.0,1.0),1.0);
}
