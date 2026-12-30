shader_type spatial;
render_mode unshaded,cull_back,shadows_disabled,fog_disabled;
varying vec3 world_n;
varying vec3 pigment;
varying float shade_weight;
void vertex(){
	world_n=MODEL_NORMAL_MATRIX*NORMAL;
	pigment=COLOR.rgb;
	shade_weight=COLOR.a;
}
void fragment(){
	vec3 n=normalize(world_n);
	float d=dot(n,normalize(vec3(-.50,.82,.39)));
	float light=smoothstep(-.18,.05,d);
	float high=smoothstep(.55,.78,d);
	vec3 shadow=pigment*vec3(.62,.67,.80)+vec3(.012,.009,.018);
	vec3 cel=mix(shadow,pigment,light);
	cel=mix(cel,min(vec3(1.),pigment*1.10+vec3(.015,.016,.005)),high*.43);
	ALBEDO=mix(pigment,cel,shade_weight);
}
