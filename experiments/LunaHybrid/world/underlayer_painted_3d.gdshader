shader_type spatial;
render_mode unshaded,cull_disabled,shadows_disabled;
uniform sampler2D plate:source_color,filter_linear,repeat_disable;
uniform vec4 screen_rect=vec4(0.0,0.0,1280.0,720.0);
uniform vec2 canvas=vec2(1280.0,720.0);
uniform bool is_lake=false;
uniform bool meadow_water=false;
uniform sampler2D shore_registration:filter_nearest,repeat_disable;
#include "res://world/underlayer_art_code.gdshaderinc"
// x, true physical shoreline Y in the projection, generated source Y.
uniform vec3 shore_map[14];
float decode_shore(vec2 packed){vec2 q=round(packed*255.0);return (q.x*256.0+q.y)/65535.0;}
vec2 shore_at(float x){
 return vec2(decode_shore(texture(shore_registration,vec2(clamp(x,0.0,1.0),.25)).rg),decode_shore(texture(shore_registration,vec2(clamp(x,0.0,1.0),.75)).rg));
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
 vec3 c=texture(plate,clamp(uv,vec2(0.0),vec2(1.0))).rgb;
 if(meadow_water){
  // Subtle shimmer only in the two authored waterfall rectangles and on
  // bright cyan pixels; no motion injected into neighboring cliffs/trees.
  float far=step(477.0,bounded.x)*step(bounded.x,610.0)*step(29.0,bounded.y)*step(bounded.y,168.0);
  float near=step(106.0,bounded.x)*step(bounded.x,251.0)*step(195.0,bounded.y)*step(bounded.y,337.0);
  float glow=smoothstep(.15,.55,c.g-c.r)*max(far,near);
  c=mix(c,c*(1.0+.11*sin(bounded.y*.12-TIME*5.0)),glow*.52);
 }
 if(meadow_water)c=lake_palette(c);
 // The main camera is clamped to the actual authored image. In an
 // intentional free-camera overscan, blend to the same blue field, never
 // stretch a hard horizontal strip of the border upwards.
 float margin=smoothstep(0.0,34.0,length(p-bounded));
 c=mix(c,vec3(.012,.103,.17),margin);
 ALBEDO=apply_art_code(c,uv,p,meadow_water);
}
