shader_type spatial;
render_mode unshaded,cull_disabled,shadows_disabled;
uniform sampler2D plate:source_color,filter_linear,repeat_disable;
uniform vec4 screen_rect=vec4(0.0,0.0,1280.0,720.0);
uniform vec2 canvas=vec2(1280.0,720.0);
uniform bool is_lake=false;
uniform bool meadow_water=false;
uniform sampler2D shore_registration:filter_nearest,repeat_disable;
uniform sampler2D extended_registration:filter_nearest,repeat_disable;
#include "res://world/underlayer_art_code.gdshaderinc"
// x, true physical shoreline Y in the projection, generated source Y.
uniform vec3 shore_map[14];
float decode_shore(vec2 packed){vec2 q=round(packed*255.0);return (q.x*256.0+q.y)/65535.0;}
vec2 shore_at(float x){
 return vec2(decode_shore(texture(shore_registration,vec2(clamp(x,0.0,1.0),.25)).rg),decode_shore(texture(shore_registration,vec2(clamp(x,0.0,1.0),.75)).rg));
}

float decode_uv(vec2 packed){vec2 b=round(packed*255.0);return (b.x*256.0+b.y)/65535.0;}
vec2 meadow_extended_uv(vec2 p){
 // Decode the packed UV samples BEFORE interpolation. Filtering packed
 // bytes quantizes the high channel on GL and visibly stair-steps ink.
 ivec2 size=textureSize(extended_registration,0);
 ivec2 half_size=ivec2(size.x,size.y/2);
 vec2 q=clamp((p-screen_rect.xy)/screen_rect.zw,vec2(0.),vec2(1.))*vec2(half_size-ivec2(1));
 ivec2 a=ivec2(floor(q)),b=min(a+ivec2(1),half_size-ivec2(1));
 vec2 f=fract(q);ivec2 off=ivec2(0,half_size.y);
 vec2 v00=vec2(decode_uv(texelFetch(extended_registration,a,0).rg),decode_uv(texelFetch(extended_registration,a+off,0).rg));
 vec2 v10=vec2(decode_uv(texelFetch(extended_registration,ivec2(b.x,a.y),0).rg),decode_uv(texelFetch(extended_registration,ivec2(b.x,a.y)+off,0).rg));
 vec2 v01=vec2(decode_uv(texelFetch(extended_registration,ivec2(a.x,b.y),0).rg),decode_uv(texelFetch(extended_registration,ivec2(a.x,b.y)+off,0).rg));
 vec2 v11=vec2(decode_uv(texelFetch(extended_registration,b,0).rg),decode_uv(texelFetch(extended_registration,b+off,0).rg));
 return mix(mix(v00,v10,f.x),mix(v01,v11,f.x),f.y);
}
void fragment(){
 vec2 p=screen_rect.xy+UV*screen_rect.zw;
 vec2 bounded=clamp(p,vec2(0.0),canvas);
 vec2 uv=bounded/canvas;
 if(is_lake){
  vec2 shore=shore_at(uv.x);
  float original_y=uv.y;
  if(original_y<=shore.x)uv.y=original_y*shore.y/max(.001,shore.x);
  else uv.y=shore.y+(original_y-shore.x)*(1.0-shore.y)/max(.001,1.0-shore.x);
  float wet=smoothstep(.16,.24,original_y)*(1.0-smoothstep(shore.x-.035,shore.x-.008,original_y));
  uv.x+=sin(uv.y*63.0+TIME*1.6+uv.x*9.0)*.0016*wet;
  uv.y+=sin(uv.x*70.0-TIME*1.25)*.0011*wet;
 }
 vec2 art_uv=meadow_water?meadow_extended_uv(p):uv;
 vec3 c=texture(plate,clamp(art_uv,vec2(0.0),vec2(1.0))).rgb;
 if(meadow_water){
  // Subtle shimmer only in the two authored waterfall rectangles and on
  // bright cyan pixels; no motion injected into neighboring cliffs/trees.
  float far=step(477.0,bounded.x)*step(bounded.x,610.0)*step(29.0,bounded.y)*step(bounded.y,168.0);
  float near=step(106.0,bounded.x)*step(bounded.x,251.0)*step(195.0,bounded.y)*step(bounded.y,337.0);
  float glow=smoothstep(.15,.55,c.g-c.r)*max(far,near);
  c=mix(c,c*(1.0+.11*sin(bounded.y*.12-TIME*5.0)),glow*.52);
 }
 // The new generated outpaint already uses the Lake deep-blue palette.
 // Meadow has actual registered outpaint; no stretched border or artificial dark band.
 float margin=meadow_water?0.0:smoothstep(0.0,34.0,length(p-bounded));
 c=mix(c,vec3(.012,.103,.17),margin);
 ALBEDO=apply_art_code(c,uv,p,meadow_water);
}
