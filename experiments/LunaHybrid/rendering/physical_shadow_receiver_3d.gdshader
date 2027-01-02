shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;
// Rays through the actual caster mesh, from an orthographic directional
// light; only collision-derived receiver triangles carry this material.
uniform sampler2D light_mask : filter_linear,repeat_disable;
uniform vec3 light_center;
uniform vec3 light_right;
uniform vec3 light_up;
uniform float span=23.0;
uniform float strength=.28;
uniform float base_blur=.07;
uniform float height_blur=.04;
uniform vec3 ink : source_color=vec3(.11,.18,.09);
uniform bool lake_region=false;
uniform bool depth_lake=false;
uniform bool temporary_surface=false;
uniform vec2 wet_points[40];
uniform int wet_count0=0;
uniform int wet_count1=0;
uniform int wet_count2=0;
uniform vec2 shore_profile[14];
varying vec3 world_p;
void vertex(){
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 // A paper-thin bias above the real collider, never a camera plate.
 VERTEX += inverse(mat3(MODEL_MATRIX))*vec3(0.,.012,0.);
}
bool inside_poly(vec2 p,int first,int count){
 bool inside=false;
 for(int i=0;i<20;i++){
  if(i>=count)break;
  int j=(i+1)%count;
  vec2 a=wet_points[first+i];vec2 b=wet_points[first+j];
  if((a.y>p.y)!=(b.y>p.y)){
   float x=(b.x-a.x)*(p.y-a.y)/(b.y-a.y)+a.x;
   if(p.x<x)inside=!inside;
  }
 }
 return inside;
}
bool is_wet(vec3 p){
 if(temporary_surface || p.y>.10) return false;
 // Exact stage projection. Meadow liquid uses authored footprints at y=0.
 if(!lake_region){
  vec2 q=vec2(p.x,p.z*.4226182617+.70*.906307787)/ (7.65/720.) + vec2(640.,360.);
  return inside_poly(q,0,wet_count0) || inside_poly(q,wet_count0,wet_count1) || inside_poly(q,wet_count0+wet_count1,wet_count2);
 }
 if(depth_lake)return p.y<-.00001;
 vec2 q=vec2(p.x-32.,p.z*.4226182617-(p.y-.70)*.906307787)/(7.65/720.)+vec2(640.,400.);
 if(q.x<167.||q.x>1113.||q.y<275.||q.y>747.)return false;
 float x=clamp(q.x/1280.,shore_profile[0].x,shore_profile[13].x);
 for(int i=1;i<14;i++){
  vec2 a=shore_profile[i-1];vec2 b=shore_profile[i];
  if(x<=b.x){
   return q.y < 800.*mix(a.y,b.y,clamp((x-a.x)/max(.0001,b.x-a.x),0.,1.));
  }
 }
 return q.y<800.*shore_profile[13].y;
}
vec4 read_mask(vec2 uv) {
 if(any(lessThan(uv,vec2(0.)))||any(greaterThan(uv,vec2(1.))))return vec4(0.);
 return texture(light_mask,uv);
}
float coverage(vec4 s,float y){
 // The caster must be above the receiver along the light ray. A lower
 // object cannot paint a shadow on an elevated terrace above it.
 float above=step((y+4.)/12.-.005,s.g);
 return s.r*s.a*above;
}
void fragment(){
 if(is_wet(world_p))discard;
 vec3 rel=world_p-light_center;
 vec2 uv=vec2(dot(rel,light_right),-dot(rel,light_up))/span+.5;
 if(any(lessThan(uv,vec2(.005)))||any(greaterThan(uv,vec2(.995))))discard;
 vec4 center=read_mask(uv);
 // Source angular extent: high silhouettes are softer than contact
 // details. Estimate from the nearby actual occluder heights. A wand
 // therefore loses most of its footprint intensity across the penumbra.
 float search=base_blur/span;
 float high=0.;
 if(center.r*center.a>.01)high=max(0.,center.g*12.-4.-world_p.y);
 for(int k=0;k<4;k++){
  float a=1.57079632679*float(k);
  vec4 s=read_mask(uv+search*vec2(cos(a),sin(a)));
  if(s.r*s.a>.01)high=max(high,s.g*12.-4.-world_p.y);
 }
 float radius=clamp(base_blur+height_blur*high,.035,.28)/span;
 float shade=.20*coverage(center,world_p.y);
 // Two jitter-free rings. This yields a continuous quiet penumbra
 // without any per-object ellipse, and never stacks self-overlapping
 // geometry as multiple sheets of dark alpha.
 for(int i=0;i<8;i++){
  float a=.78539816339*float(i);
  vec2 d=vec2(cos(a),sin(a));
  shade+=.075*coverage(read_mask(uv+d*radius*.55),world_p.y);
 }
 for(int i=0;i<8;i++){
  float a=.78539816339*(float(i)+.5);
  vec2 d=vec2(cos(a),sin(a));
  shade+=.025*coverage(read_mask(uv+d*radius),world_p.y);
 }
 ALBEDO=ink;
 ALPHA=clamp(strength*shade,0.,.48);
}
