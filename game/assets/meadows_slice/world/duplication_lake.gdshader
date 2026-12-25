shader_type canvas_item;
render_mode unshaded;
uniform float movement : hint_range(0.0,1.0) = 1.0;
float shore(float x) {
  // Smooth polyline estimate of the actual bank, with generous interior margin.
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
float front(vec2 p,float phase,float speed,float t){
 float age=fract(t*speed+phase); float env=sin(age*3.14159265); env*=env;
 float y=.20+.40*age+.025*sin(p.x*7.5+phase*8.)+.009*cos(p.x*18.+phase*5.);
 float d=p.y-y;
 float crest=exp(-pow(d/.010,2.)); float tail=exp(-pow((d+.015)/.019,2.));
 float across=.65+.35*sin(p.x*8.+phase*10.0+age*2.);
 return env*(crest-.25*tail)*across;
}

// 03: softly advected underwater light, 04: living reflections of the cave,
// 05: softened, slowed surface fronts. The approved art and shore never move.
void fragment() {
  vec2 p=UV;
  float t=TIME;
  float w=wet(p);
  float reflected=w*smoothstep(.195,.238,p.y)*(1.0-smoothstep(.33,.405,p.y));
  float reflection_wave=sin(p.y*134.0-t*2.35+p.x*8.0)*.0042+sin(p.y*61.0+t*.82)*.0034;
  vec2 q=p+vec2(reflection_wave,0.0)*reflected*movement;
  vec3 base=texture(TEXTURE,q).rgb;
  float reflection_sheen=.5+.5*sin(p.y*68.0-t*1.25+p.x*3.0);
  vec3 reflected_light=TINT*reflected*(reflection_sheen-.5)*.043;
  vec2 ncoord=p*vec2(5.5,12.0);
  float n=noise2(ncoord+vec2(t*.28,t*.09));
  float m=noise2(ncoord*1.15+vec2(-t*.12,t*.16)+vec2(8.7,3.8));
  float glow=smoothstep(.38,.75,.58*n+.42*m);
  float depth=smoothstep(.22,.6,p.y);
  vec3 underwater_light=vec3(.04,.55,.72)*(glow-.26)*.20*w*(.55+.45*depth);
  float soft_wave=front(p,.02,.068,t)+front(p,.39,.058,t)+front(p,.73,.053,t);
  vec3 surface_light=TINT*soft_wave*w*.052;
  COLOR = vec4(clamp(base+movement*(underwater_light+reflected_light+surface_light),0.0,1.0),1.0);
}
