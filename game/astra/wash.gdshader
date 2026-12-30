shader_type spatial;
render_mode cull_disabled,ambient_light_disabled,specular_disabled,fog_disabled;
uniform sampler2D paint:source_color,filter_linear,repeat_disable;
uniform float phase;
varying vec2 coord;varying vec3 base;
void vertex(){coord=UV;NORMAL=vec3(0.,1.,0.);}
void fragment(){
 vec2 uv=coord;
 vec3 raw=texture(paint,uv).rgb;
 float near_fall=1.-smoothstep(.046,.083,abs(uv.x-.104));
 float far_fall=1.-smoothstep(.023,.055,abs(uv.x-.415));
 float falls=max(near_fall*step(.276,uv.y)*step(uv.y,.46),far_fall*step(uv.y,.24));
 float water=smoothstep(.04,.19,raw.b-raw.r)*smoothstep(.5,.8,raw.g);
 uv.y+=falls*water*.005*sin(uv.y*98.-phase*7.+uv.x*72.);
 uv.x+=falls*water*.0015*sin(uv.y*128.-phase*6.);
 vec3 c=texture(paint,uv).rgb;
 c+=.079*falls*water*smoothstep(.52,.96,sin(uv.y*125.-phase*8.+3.*sin(uv.x*177.)));
 ALBEDO=vec3(1.);base=c;
}
void light(){
 vec3 c=base*mix(vec3(.62,.67,.83),vec3(1.),smoothstep(.0,1.,ATTENUATION));
 DIFFUSE_LIGHT+=pow((c+.055)/1.055,vec3(2.4));
}
