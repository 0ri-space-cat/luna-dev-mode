shader_type spatial;
render_mode unshaded,cull_back,fog_disabled;
uniform vec4 liquid_color : source_color=vec4(.91,.18,.40,1.);
varying vec3 local_p;
varying vec3 world_n;
void vertex(){local_p=VERTEX;world_n=MODEL_NORMAL_MATRIX*NORMAL;}
void fragment(){
 vec3 n=normalize(NORMAL);
 float edge=smoothstep(.15,.55,abs(n.z));
 float surface=.018+.006*sin(local_p.x*24.+local_p.z*16.);
 float fill=(1.-smoothstep(surface-.004,surface+.004,local_p.y))*smoothstep(-.116,-.097,local_p.y)*edge;
 float shade=smoothstep(-.25,.25,dot(normalize(world_n),normalize(vec3(-.52,.78,.43))));
 vec3 glass=mix(vec3(.71,.57,.79),vec3(.95,.83,.97),shade);
 vec3 fluid=mix(liquid_color.rgb*.66,liquid_color.rgb,shade);
 vec3 painted=mix(glass,fluid,fill);
 float reflection=pow(max(0.,dot(n,normalize(vec3(-.43,.44,.78)))),25.);
 ALBEDO=mix(painted,vec3(.99,.97,1.),reflection*.8);
}
