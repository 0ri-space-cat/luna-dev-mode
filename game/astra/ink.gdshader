shader_type spatial;
render_mode unshaded,depth_draw_never,depth_test_disabled,cull_disabled,fog_disabled,shadows_disabled;
uniform sampler2D scene:hint_screen_texture,filter_nearest,repeat_disable;
uniform sampler2D depth_map:hint_depth_texture,filter_nearest,repeat_disable;
uniform float width=1.65;
uniform bool mark=false;
uniform vec4 accent:source_color;
void vertex(){ POSITION=vec4(VERTEX.xy,1.,1.); }
uniform sampler2D segments:filter_nearest,repeat_disable;
float tag(vec2 uv){return round(texture(segments,uv).r*12.);}
void fragment(){
 vec2 p=SCREEN_UV;
 vec3 c=texture(scene,p).rgb;
 float id=tag(p);
 float d=texture(depth_map,p).r;
 float line=0.;
 float halo=0.;
 for(int i=0;i<8;i++){
  float angle=float(i)*.785398;
  vec2 step_uv=vec2(cos(angle),sin(angle))/VIEWPORT_SIZE;
  vec2 q=p+step_uv*width;
  if(mark && id<.5 && tag(p+step_uv*(width+2.6))>=5.)halo=1.;
  float other=tag(q);
  if(id+other<.5)continue;
  if(id*other<.5){
   line=max(line,id<.5?.92:.68);
  }else if(id!=other){
   if(texture(depth_map,q).r<d)line=max(line,.88);
  }else{
   vec2 r=p+step_uv;
   float gap=abs(texture(depth_map,r).r-d);
   float diff=length(texture(scene,r).rgb-c);
   line=max(line,max(.74*smoothstep(.0012,.0038,gap),.67*smoothstep(.29,.55,diff)));
  }
 }
 ALBEDO=mix(c,min(c,vec3(.218,.098,.246)),line);
 ALBEDO=mix(ALBEDO,accent.rgb,halo*(1.-line));
 ALPHA=1.;
}
