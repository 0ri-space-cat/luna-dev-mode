shader_type spatial;
render_mode unshaded,cull_disabled,depth_prepass_alpha,shadows_disabled,fog_disabled;
varying vec4 pigment;
varying vec3 nrm;
void vertex(){pigment=COLOR;nrm=MODEL_NORMAL_MATRIX*NORMAL;}
void fragment(){
 float d=dot(normalize(nrm),normalize(vec3(-.35,.85,.39)));
 float edge=1.-smoothstep(.06,.24,abs(dot(normalize(NORMAL),normalize(VIEW))));
 vec3 silk=mix(pigment.rgb*vec3(.85,.76,.98),pigment.rgb,smoothstep(-.24,.15,d));
 ALBEDO=mix(silk,vec3(1.,.92,.88),.34*edge);
 ALPHA=pigment.a;
}
