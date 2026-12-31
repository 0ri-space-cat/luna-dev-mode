shader_type spatial;
render_mode unshaded,cull_disabled,depth_prepass_alpha,shadows_disabled,fog_disabled;
varying vec4 pigment;
varying vec3 nrm;
void vertex(){pigment=COLOR;nrm=MODEL_NORMAL_MATRIX*NORMAL;}
void fragment(){
 float d=dot(normalize(nrm),normalize(vec3(-.35,.85,.39)));
 ALBEDO=mix(pigment.rgb*vec3(.88,.81,.90),pigment.rgb,smoothstep(-.18,.08,d));
 ALPHA=pigment.a;
}
