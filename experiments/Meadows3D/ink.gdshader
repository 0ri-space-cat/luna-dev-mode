shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 frame_size;
uniform vec2 center;
uniform vec2 orb;
uniform float height;
uniform float pitch;
uniform float radius;
uniform float phase;
uniform float mode;
uniform vec2 mark;
uniform vec2 extent;
uniform float focus;

uniform float casting;

vec3 tap(vec2 p){
 return texture(screen_tex,clamp(p/frame_size,vec2(0.0),vec2(1.0))).rgb;
}
float border(vec3 a,vec3 b){
 vec3 d=abs(a-b);
 return smoothstep(.124,.275,max(max(d.x,d.y),d.z));
}
vec3 paint(vec2 p){
 float unit=frame_size.y/height;
 vec3 src=tap(p);
 vec2 dx=vec2(1.,0.);
 vec2 dy=dx.yx;
 float edge=max(max(border(src,tap(p+dx)),border(src,tap(p+dy))),.55*max(border(src,tap(p-dx)),border(src,tap(p-dy))));
 vec3 ink=vec3(.105,.055,.16);
 bool leaf=src.g>src.r*1.07 && src.g>src.b*1.13;
 if(leaf || (src.g>src.r && src.b>src.r && src.b>.69)){edge*=.28;}
 if(src.r>.94 && src.g>.94 && src.b<.86){edge*=.29;}
 vec3 result=mix(src,ink,edge*.83);
 vec2 ground=(p-frame_size*.5)/unit;
 ground.y/=pitch;
 vec2 world=ground+center;
 // Two bands of shade and narrow rays cross only the grass.
 bool lawn=src.r>.52 && src.g>src.r+.02 && src.b<.57;
 if(lawn){
  float band=world.x+.54*world.y;
  float drift=sin(phase*.75+world.y*1.7)*.07;
  float shade=smoothstep(3.75,6.6,abs(band)+drift);
  shade+=.12*smoothstep(.2,.94,sin(2.4*band+drift))*smoothstep(3.,6.,abs(band));
  vec3 meadow=mix(src,src*vec3(.39,.8,.99)+vec3(.0,.01,.17),min(1.,shade));
  meadow+=vec3(.078,.039,.006)*smoothstep(.33,.99,cos(1.82*band+drift));
  result=mix(meadow,ink,edge*.38);
 }
 if(src.r<.18 && src.b>.8 && src.g>.55){
  float ripple=sin(world.y*31.+phase*3.+4.*sin(4.*world.x));
  result=mix(src,vec3(.65,1.,1.),.13*smoothstep(.86,1.,ripple));
 }
 if(src.r>.21 && src.b>.86 && src.g>.55 && src.g>src.r+.21 && src.b>src.r+.14 && world.y> -9.5 && world.x< -1.05){
  float fall=world.y*6.6-4.9*phase+2.*sin(world.x*21.);
  float streak=pow(max(0.,sin(39.*world.x+.5*sin(world.y*3.-phase))),10.);
  result=mix(result,vec3(.86,1.,1.),.38*streak*smoothstep(-.4,.93,cos(fall)));
 }
 vec2 rel=(p-orb)/unit;
 float ring=length(rel/vec2(1.,pitch));
 if(mode>.5){
  vec2 grid=abs(fract(world)-.5);
  float light=1.-smoothstep(.005,.023,min(grid.x,grid.y*pitch));
  vec3 c=mix(vec3(.026,.06,.202),vec3(.045,.28,.48),dot(src,vec3(.25,.57,.18)));
  c+=vec3(.04,.31,.36)*light*.65;
  c=mix(c,vec3(.29,.98,1.),edge);
  float sphere=length(rel);
  c+=vec3(.05,.4,.51)*exp(-23.*abs(sphere-radius));
  result=mix(result,c,smoothstep(radius-.018,radius+.018,sphere));
 }else if(casting>.5){
  result=mix(result,vec3(.99,.97,.55),.8*(1.-smoothstep(.018,.052,abs(ring-radius))));
 }
 if(mode<.5 && focus>.5){
  vec2 d=(p-mark)/extent;
  float arc=length(d);
  float theta=atan(d.y,d.x);
  float stripes=smoothstep(.53,.67,cos(theta*8.+phase*1.35));
  result=mix(result,mix(vec3(.46,1.,1.),vec3(1.,.77,.25),.5+.5*cos(theta+phase*3.)),stripes*(1.-smoothstep(1.,3.,abs(arc-1.)*extent.x)));
 }
 return result;
}
void fragment(){
 COLOR=vec4(paint(SCREEN_UV*frame_size),1.);
}
