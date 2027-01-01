shader_type canvas_item;
render_mode unshaded;
uniform sampler2D silhouette_mask : filter_linear, repeat_disable;
uniform vec4 ink : source_color = vec4(1.0);
uniform float stroke_width_px=4.8;
uniform float edge_softness=.15;
float silhouette(vec2 uv) {
 if(min(uv.x,uv.y)<0.0||max(uv.x,uv.y)>1.0)return 0.0;
 return texture(silhouette_mask,uv).a;
}
// Exactly the twelve authored F6 silhouette dilation directions.
float around(vec2 uv,vec2 x,vec2 y) {
 vec2 a=.8660254*x+.5*y;vec2 b=.5*x+.8660254*y;
 vec2 c=-.5*x+.8660254*y;vec2 d=-.8660254*x+.5*y;
 float axis=max(max(silhouette(uv+x),silhouette(uv-x)),max(silhouette(uv+y),silhouette(uv-y)));
 float first=max(max(silhouette(uv+a),silhouette(uv-a)),max(silhouette(uv+b),silhouette(uv-b)));
 float second=max(max(silhouette(uv+c),silhouette(uv-c)),max(silhouette(uv+d),silhouette(uv-d)));
 return max(axis,max(first,second));
}
void fragment(){
 vec2 uv=SCREEN_UV;
 float center=silhouette(uv);
 float coverage=0.0;
 if(center<.995){
  vec2 x=vec2(SCREEN_PIXEL_SIZE.x,0.0);
  vec2 y=vec2(0.0,SCREEN_PIXEL_SIZE.y);
  float dilated=around(uv,stroke_width_px*x,stroke_width_px*y);
  coverage=smoothstep(.5-edge_softness,.5+edge_softness,dilated)*(1.0-center);
 }
 COLOR=vec4(ink.rgb,coverage*ink.a);
}
