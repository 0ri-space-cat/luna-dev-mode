shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;
uniform float time_value=0.;
uniform float fade=1.;
varying vec3 local_entry;
varying vec3 local_ray;
varying vec4 clip_entry;
varying vec4 clip_ray;
float hash31(vec3 p){
 p=fract(p*.1031);p+=dot(p,p.yzx+33.33);return fract((p.x+p.y)*p.z);
}
float noise3(vec3 p){
 vec3 i=floor(p);vec3 f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(mix(hash31(i),hash31(i+vec3(1.,0.,0.)),f.x),mix(hash31(i+vec3(0.,1.,0.)),hash31(i+vec3(1.,1.,0.)),f.x),f.y),mix(mix(hash31(i+vec3(0.,0.,1.)),hash31(i+vec3(1.,0.,1.)),f.x),mix(hash31(i+vec3(0.,1.,1.)),hash31(i+vec3(1.,1.,1.)),f.x),f.y),f.z);
}
void vertex(){
 local_entry=VERTEX;
 local_ray=normalize((inverse(MODEL_MATRIX)*vec4(-INV_VIEW_MATRIX[2].xyz,0.)).xyz);
 clip_entry=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
 clip_ray=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(local_ray,0.);
}
void fragment(){
 vec3 dir=normalize(local_ray);
 vec3 inv=1./(dir+sign(dir)*.00001+vec3(.0000001));
 vec3 exits=max((-vec3(.5)-local_entry)*inv,(vec3(.5)-local_entry)*inv);
 float back=max(0.,min(exits.x,min(exits.y,exits.z)));
 if(back<.0001)discard;
 float step_size=back/18.;
 float trans=1.;float tint=0.;float first=-1.;
 for(int i=0;i<18;i++){
  float t=(float(i)+.5)*step_size;
  vec3 p=local_entry+dir*t;
  float n=noise3(p*8.+vec3(time_value*.38,-time_value*.24,time_value*.12));
  float shell=1.-length(p*2.);
  float density=smoothstep(.03,.24,shell+(n-.55)*.34)*(.38+.55*n);
  float opacity=1.-exp(-density*step_size*1.12);
  if(density>.075&&first<0.)first=t;
  tint+=trans*opacity*n;trans*=1.-opacity;
 }
 float alpha=1.-trans;
 if(alpha<.012||first<0.)discard;
 float blend=tint/max(alpha,.001);
 vec3 purple=vec3(.74,.53,.98);vec3 blue=vec3(.61,.79,.99);vec3 lilac=vec3(.89,.76,.98);
 ALBEDO=mix(mix(purple,blue,smoothstep(.30,.64,blend)),lilac,smoothstep(.56,.85,blend));
 ALPHA=min(.58,alpha)*fade;
 vec4 clip_at=clip_entry+clip_ray*first;
 DEPTH=clamp((clip_at.z/clip_at.w-CLIP_SPACE_FAR)/(1.-CLIP_SPACE_FAR),0.,1.);
}
