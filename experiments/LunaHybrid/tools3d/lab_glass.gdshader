shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// Paint the optical contents on the continuous, curved glass surface.
// The liquid region is smooth and volumetric; no offset spheres or decals.
varying vec3 local_p;
varying vec3 world_n;
void vertex(){
	local_p=VERTEX;
	world_n=MODEL_NORMAL_MATRIX*NORMAL;
}
uniform vec3 daylight_ambient=vec3(1.0);
void fragment(){
	vec3 n=normalize(NORMAL);
	float edge=smoothstep(.35,.68,abs(n.z));
	float surface=.168+.011*sin(local_p.x*15.+local_p.z*8.);
	float fill=(1.-smoothstep(surface-.006,surface+.006,local_p.y))*smoothstep(-.072,-.039,local_p.y)*edge;
	vec3 cyan=vec3(.20,.82,.91);
	vec3 blue=vec3(.20,.54,.88);
	vec3 liquid=mix(cyan,blue,smoothstep(-.02,.16,local_p.y));
	float shade=smoothstep(-.28,.22,dot(normalize(world_n),normalize(vec3(-.52,.78,.43))));
	vec3 glass=mix(vec3(.64,.82,.93),vec3(.86,.96,1.),shade);
	vec3 painted=mix(glass,liquid,fill);
	// A soft continuous glint follows the actual glass normals.
	float reflection=pow(max(0.,dot(n,normalize(vec3(-.43,.44,.78)))),25.);
	ALBEDO=mix(painted,vec3(.99,.99,1.),reflection*.85);

 ALBEDO*=daylight_ambient;
}
