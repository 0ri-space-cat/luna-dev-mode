shader_type spatial;
render_mode unshaded,cull_back,shadows_disabled,fog_disabled;
uniform sampler2D pigment : source_color,filter_linear_mipmap,repeat_disable;
uniform float hue_shift=0.;
varying vec3 local_normal;
varying float oblique;
void vertex(){local_normal=NORMAL;vec3 view_forward=normalize((MODELVIEW_MATRIX*vec4(0.,.422618,.906308,0.)).xyz);oblique=1.-abs(view_forward.z);}
vec3 rgb_to_hsv(vec3 c){vec4 K=vec4(0.,-1./3.,2./3.,-1.);vec4 p=mix(vec4(c.bg,K.wz),vec4(c.gb,K.xy),step(c.b,c.g));vec4 q=mix(vec4(p.xyw,c.r),vec4(c.r,p.yzx),step(p.x,c.r));float d=q.x-min(q.w,q.y);float e=1.e-10;return vec3(abs(q.z+(q.w-q.y)/(6.*d+e)),d/(q.x+e),q.x);}
vec3 hsv_to_rgb(vec3 c){vec3 p=abs(fract(c.xxx+vec3(1.,2./3.,1./3.))*6.-3.);return c.z*mix(vec3(1.),clamp(p-1.,0.,1.),c.y);}
void fragment(){
 vec4 texel=texture(pigment,UV);
 vec3 hsv=rgb_to_hsv(texel.rgb);
 // Recolor living foliage only, preserving bark and the dark authored ink.
 float mask=smoothstep(-.018,.025,texel.g-texel.r)*smoothstep(.09,.18,hsv.z)*smoothstep(.14,.28,hsv.y);
 hsv.x=fract(.30+hue_shift+(hsv.x-.30)*.22);
 hsv.y*=.86;
 float active=smoothstep(.0,.08,min(hue_shift,1.-hue_shift));
 vec3 tinted=mix(texel.rgb,hsv_to_rgb(hsv),mask*active);
 // From oblique angles the side volumes show a solid pigment instead of
 // stretching the front brush marks. Front view keeps original artist pigment.
 vec3 n=normalize(local_normal);
 float face_camera=abs(dot(n,normalize(vec3(0.,.422618,.906308))));
 float side=1.-smoothstep(.40,.70,face_camera);
 vec3 side_color=mix(vec3(.43,.16,.28),vec3(.07,.32,.34),smoothstep(.53,.44,UV.y));
 vec3 side_hsv=rgb_to_hsv(side_color);side_hsv.x=fract(.30+hue_shift+(side_hsv.x-.30)*.22);
 side_color=mix(side_color,hsv_to_rgb(side_hsv),(1.-smoothstep(.44,.53,UV.y))*active);
 ALBEDO=mix(tinted,side_color,side*.95*smoothstep(.025,.19,oblique));
}
