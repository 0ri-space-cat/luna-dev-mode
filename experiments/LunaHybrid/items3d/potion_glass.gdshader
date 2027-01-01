shader_type spatial;
render_mode unshaded,cull_back,fog_disabled;
uniform vec4 liquid_color : source_color=vec4(.9,.45,.61,1.);
uniform float fill_y=.03;
uniform float bottom_y=-.14;
uniform bool hourglass=false;
varying vec3 local_p;
varying vec3 world_n;
void vertex(){local_p=VERTEX;world_n=MODEL_NORMAL_MATRIX*NORMAL;}
#include "res://rendering/toon_style_3d.gdshaderinc"
#include "res://rendering/wand_hack_feedback_3d.gdshaderinc"
void fragment(){
 float d=luna_toon_key(normalize(world_n));
 float line=fill_y+.003*sin(local_p.x*35.);
 float fill=1.-smoothstep(line-.002,line+.002,local_p.y);
 if(hourglass){fill=max(1.-smoothstep(-.04,-.036,local_p.y),smoothstep(.012,.018,local_p.y)*(1.-smoothstep(.081,.085,local_p.y)));}
 float rim=smoothstep(.011,.019,local_p.y-bottom_y);
 float edge=smoothstep(.08,.30,abs(normalize(NORMAL).z));
 vec3 base=vec3(.75,.57,.81);
 vec3 glass=mix(base*vec3(.79,.76,.82),base,smoothstep(-.23,-.17,d));
 vec3 fluid=mix(liquid_color.rgb*vec3(.79,.76,.82),liquid_color.rgb,smoothstep(-.23,-.17,d));
 vec3 col=mix(glass,fluid,fill*rim*edge);
 float glint=smoothstep(.91,.935,dot(normalize(NORMAL),normalize(vec3(-.50,.43,.75))));
 col=mix(col,vec3(1.,.98,1.),glint*.93);
 ALBEDO=luna_hack_wash(col*daylight_ambient,FRAGCOORD.xy);
}
