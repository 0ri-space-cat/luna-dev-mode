// A small physical ground light projected into the authored plate's source
// coordinates; not a screen-space wash. Each radius is in source pixels.
uniform int local_glow_count=0;
uniform vec4 local_glow_sources[8];
uniform vec4 local_glow_rect=vec4(0.,0.,1280.,720.);
float local_glow_at(vec2 pixel){
 float strength=0.;
 for (int i=0;i<8;i++){
  if(i>=local_glow_count){break;}
  vec4 source=local_glow_sources[i];
  vec2 ground_delta=(pixel-source.xy)*vec2(1.,2.3662016);
  float distance_px=length(ground_delta)/max(source.z,1.);
  float f=1.-smoothstep(0.,1.,distance_px);
  strength=max(strength,f*f*source.w);
 }
 return strength;
}
vec3 local_glow_meadow(vec3 graded,vec3 source,vec2 pixel){
 float v=local_glow_at(pixel);
 vec3 lit=clamp(source*vec3(1.03,1.0,.90)+vec3(.025,.013,0.),0.,1.);
 return mix(graded,lit,v);
}
