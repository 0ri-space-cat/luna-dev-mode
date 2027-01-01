shader_type spatial;
render_mode unshaded,cull_back,shadows_disabled,fog_disabled;
#include "res://rendering/underlayer_actor_palette_3d.gdshaderinc"
uniform vec4 pigment_dark : source_color=vec4(.08,.30,.31,1.);
uniform vec4 pigment_mid : source_color=vec4(.36,.63,.30,1.);
uniform vec4 pigment_light : source_color=vec4(.72,.80,.20,1.);
uniform vec3 daylight_ambient=vec3(1.);
uniform float hue_shift=0.;
uniform bool wood=false;
uniform bool leaf_layers=true;
uniform vec3 crown_center=vec3(0.);
uniform vec3 crown_radii=vec3(1.);
uniform float crown_phase=0.;
// CUSTOM0 carries the unmoving authored rest-space xyz on a skinned mesh.
uniform bool frozen_rest_pattern=false;
varying vec3 world_n;
varying vec3 local_p;
void vertex(){world_n=MODEL_NORMAL_MATRIX*NORMAL;local_p=frozen_rest_pattern?CUSTOM0.xyz:VERTEX;}
vec3 rgb_to_hsv(vec3 c){vec4 K=vec4(0.,-1./3.,2./3.,-1.);vec4 p=mix(vec4(c.bg,K.wz),vec4(c.gb,K.xy),step(c.b,c.g));vec4 q=mix(vec4(p.xyw,c.r),vec4(c.r,p.yzx),step(p.x,c.r));float d=q.x-min(q.w,q.y);float e=1.e-10;return vec3(abs(q.z+(q.w-q.y)/(6.*d+e)),d/(q.x+e),q.x);}
vec3 hsv_to_rgb(vec3 c){vec3 p=abs(fract(c.xxx+vec3(1.,2./3.,1./3.))*6.-3.);return c.z*mix(vec3(1.),clamp(p-1.,0.,1.),c.y);}
vec3 repaint(vec3 col){vec3 hsv=rgb_to_hsv(col);float active=smoothstep(.0,.08,min(hue_shift,1.-hue_shift));hsv.x=fract(.30+hue_shift+(hsv.x-.30)*.22);hsv.y*=.82;return mix(col,hsv_to_rgb(hsv),active);}
void fragment(){
 vec3 n=normalize(world_n);
 float light=dot(n,normalize(vec3(-.50,.80,.36)));
 // The painterly source uses broad hue-shaped light and shadow, not plastic
 // specular highlights. Keep a soft transition between tidy cel bands.
 float lit=smoothstep(-.22,-.075,light);
 float top=smoothstep(.42,.60,light);
 vec3 dark=pigment_dark.rgb;vec3 mid=pigment_mid.rgb;vec3 high=pigment_light.rgb;
 if(!wood){dark=repaint(dark);mid=repaint(mid);high=repaint(high);}
 vec3 color=mix(dark,mid,lit);color=mix(color,high,top);
 if(!wood && leaf_layers){
  // Rounded leaf-layer ridges wrap the 3D crown, with curved/scalloped edges
  // rather than a pasted illustration. Quiet shadow accents suggest leaves.
  vec3 q=(local_p-crown_center)/crown_radii;
  float angle=atan(q.z,q.x);
  float band=q.y-(.23+.085*cos(angle*8.+crown_phase)+.04*sin(angle*3.));
  float accent=1.-smoothstep(.012,.048,abs(band));
  float under=q.y-(-.28+.07*cos(angle*7.-crown_phase)+.065*sin(angle*3.));
  accent=max(accent,(1.-smoothstep(.008,.045,abs(under)))*.65);
  color=mix(color,dark,accent*.36);
  color=mix(color,high,(1.-smoothstep(.006,.032,abs(band-.046)))*.12);
 }
 if(wood){
  // Subtle flowing grain on the actual curved solid; no painted image projection.
  float grain=sin(local_p.y*3.1+local_p.x*15.0+local_p.z*8.0);
  color=mix(color,mid,.13*smoothstep(.60,.90,grain));
 }
 ALBEDO=color*daylight_ambient;
 ALBEDO=underlayer_fill(ALBEDO,NORMAL);
}
