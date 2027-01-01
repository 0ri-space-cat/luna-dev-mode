shader_type canvas_item;
render_mode unshaded;
uniform int mode = 1;
uniform float distortion : hint_range(0.0,1.0) = 0.0;
uniform float motion_time = 0.0;
uniform vec2 box_origin = vec2(0.2,0.2);
uniform vec2 box_size = vec2(0.1,0.25);
uniform vec2 viewport_pixels = vec2(1280.0,720.0);
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
 vec2 uv=UV;
 vec2 screen=SCREEN_UV;
 vec2 delta_x=dFdx(uv);
 vec2 delta_y=dFdy(uv);
 float q=distortion;
 float h=clamp((screen.y-box_origin.y)/max(0.01,box_size.y),0.0,1.0);
 vec4 base=texture(TEXTURE,uv);
 vec4 out_color=base;
 if(mode==1){
  float veiling=smoothstep(.72,1.0,q);
  out_color.rgb=mix(base.rgb,vec3(1.0,.90,.98),.45*veiling);
  out_color.a*=1.0-.93*veiling;
 }else if(mode==2){
  float energize=smoothstep(.1,.45,q);
  float split=1.5+3.0*energize;
  vec4 cyan=texture(TEXTURE,uv+delta_x*split);
  vec4 rose=texture(TEXTURE,uv-delta_x*split);
  float outside_c=max(0.0,cyan.a-base.a);
  float outside_r=max(0.0,rose.a-base.a);
  float alpha=max(base.a,max(outside_c,outside_r)*energize);
  vec3 b=mix(base.rgb,vec3(.27,.78,1.0),.55*energize);
  vec3 ink=vec3(.36,.90,1.0)*outside_c+vec3(1.0,.31,.66)*outside_r;
  out_color=vec4((b*base.a+ink*energize)/max(.001,base.a+(outside_c+outside_r)*energize),alpha);
  float beat=step(.42,fract(floor(motion_time*16.0)*.618));
  out_color.a*=mix(1.0,1.0-.80*beat,smoothstep(.76,1.0,q));
 }else if(mode==3){
  float paper=smoothstep(.18,.75,q);
  float luminance=dot(base.rgb,vec3(.299,.587,.114));
  vec3 ink=mix(vec3(.24,.14,.30),vec3(1.0,.93,.82),smoothstep(.10,.82,luminance));
  float rim=max(0.0,base.a-min(min(texture(TEXTURE,uv+delta_x*2.0).a,texture(TEXTURE,uv-delta_x*2.0).a),min(texture(TEXTURE,uv+delta_y*2.0).a,texture(TEXTURE,uv-delta_y*2.0).a)));
  out_color.rgb=mix(mix(base.rgb,ink,paper*.62),vec3(.30,.17,.35),rim*paper*.65);
  out_color.a*=1.0-.92*smoothstep(.84,1.0,q);
 }else if(mode==4){
  float cutoff=1.0-q*1.14;
  float mask=1.0-smoothstep(cutoff-.045,cutoff+.045,h);
  float beam=1.0-smoothstep(.015,.065,abs(h-cutoff));
  out_color.rgb=mix(base.rgb,vec3(.42,.95,1.0),beam*.90);
  out_color.a=base.a*max(mask,beam*.65);
 }else if(mode==5){
  float block=1.0+11.0*smoothstep(.06,.82,q);
  vec2 fp=screen*viewport_pixels;
  vec2 cell=floor(fp/block);
  vec2 sampled=(cell+.5)*block;
  vec2 jump=sampled-fp;
  vec4 pix=texture(TEXTURE,uv+delta_x*jump.x+delta_y*jump.y);
  float order=hash2(cell);
  float reveal=1.0-smoothstep(order-.07,order+.05,smoothstep(.22,1.0,q));
  vec3 flash=mix(pix.rgb,vec3(.79,.88,1.0),smoothstep(.48,.92,q)*.38);
  out_color=vec4(flash,pix.a*reveal);
 }else if(mode==6){
  out_color.a*=1.0-smoothstep(.18,.92,q);
 }else if(mode==7){
  out_color.a*=1.0-smoothstep(.38,.86,q);
 }
 COLOR=out_color;
}
