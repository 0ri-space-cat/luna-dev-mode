shader_type canvas_item;
render_mode unshaded;
// Actual target-local painted HUD capture, never the scene or neighbouring UI.
uniform sampler2D source_tex : filter_linear,repeat_disable;
uniform vec2 registration_px=vec2(0.);
uniform vec2 whole_shift_px=vec2(0.);
uniform float ghost=0.;
uniform float wash=0.;
uniform float fade=1.;
uniform vec4 outline_color : source_color=vec4(0.);
uniform float outline_width=0.;
uniform bool outline_only=false;
varying vec4 tint;
void vertex(){tint=COLOR;}
vec4 source_at(vec2 p){
 if(min(p.x,p.y)<0.0||max(p.x,p.y)>1.0)return vec4(0.);
 vec4 s=texture(source_tex,p);
 s.rgb=clamp(s.rgb/max(s.a,.00001),vec3(0.),vec3(1.));
 return s;
}
void fragment(){
 vec2 shifted=UV-whole_shift_px*TEXTURE_PIXEL_SIZE;
 vec4 main=source_at(shifted);
 float lum=dot(main.rgb,vec3(.299,.587,.114));
 vec3 pale=mix(vec3(.36,.85,1.),vec3(.91,1.,1.),.50+.38*lum);
 // The original letterforms stay crisp, just as on the actual 3D model.
 vec3 core=mix(main.rgb,pale,wash);
 float ma=source_at(shifted-registration_px*TEXTURE_PIXEL_SIZE).a*.96*ghost*fade;
 float cy=source_at(shifted+registration_px*.85*TEXTURE_PIXEL_SIZE).a*.92*ghost*fade;
 float back_a=max(ma,cy);
 float edge=0.;
 if(outline_width>0.){
  for(int i=0;i<16;i++){
   float angle=float(i)*6.2831853/16.;
   edge=max(edge,source_at(shifted+vec2(cos(angle),sin(angle))*outline_width*TEXTURE_PIXEL_SIZE).a);
  }
  edge=max(0.,edge-main.a)*outline_color.a;
 }
 vec3 back=mix(vec3(.95,.12,.68),vec3(.07,.82,1.),step(ma,cy));
 float rear_a=back_a+edge*(1.-back_a);
 vec3 rear=(back*back_a+outline_color.rgb*edge*(1.-back_a))/max(.001,rear_a);
 float a=main.a+rear_a*(1.-main.a);
 vec3 rgb=(core*main.a+rear*rear_a*(1.-main.a))/max(.001,a);
 COLOR=outline_only ? vec4(outline_color.rgb,edge)*tint : vec4(rgb,a)*tint;
}
