shader_type spatial;
render_mode unshaded,cull_back,shadows_disabled,fog_disabled;
varying vec3 local_color;
varying vec3 nrm;
void vertex(){local_color=COLOR.rgb;nrm=MODEL_NORMAL_MATRIX*NORMAL;}
void fragment(){
 float d=dot(normalize(nrm),normalize(vec3(-.35,.85,.39)));
 // Soft but saturated pastel ink, no gloss or harsh realistic highlights.
 ALBEDO=mix(local_color*vec3(.82,.77,.89),local_color,smoothstep(-.30,.42,d));
}
