shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

varying vec3 world_n;
varying vec3 base;
varying float fabric;
uniform vec4 fabric_tint : source_color = vec4(.57,.30,.76,1.);
uniform float recolor_strength = 0.0;
void vertex() {
	world_n = MODEL_NORMAL_MATRIX * NORMAL;
	base = COLOR.rgb;
	fabric = COLOR.a;
}
void fragment() {
	vec3 n = normalize(world_n);
	vec3 luma = vec3(.2126,.7152,.0722);
	vec3 tint = fabric_tint.rgb / max(.05,dot(fabric_tint.rgb,luma));
	vec3 local_base = mix(base,clamp(tint*dot(base,luma),vec3(0.),vec3(1.)),fabric*recolor_strength);
	float d = dot(n, normalize(vec3(-.52, .78, .43)));
	// Broad cel bands. Tint the shadow instead of adding specular light.
	float half_light = smoothstep(-.24, -.09, d);
	float sunlight = smoothstep(.44, .57, d);
	vec3 shade = mix(local_base * vec3(.765,.71,.86)+vec3(.039,.015,.037),
	                 local_base * vec3(.972,.939,.99),half_light);
	shade = mix(shade,local_base*vec3(1.039,1.05,1.006)+vec3(.023,.011,.002),sunlight);
	float edge = 1.-smoothstep(.05,.35,abs(dot(normalize(NORMAL),VIEW)));
	shade += vec3(.072,.048,.022)*edge*smoothstep(.35,.8,d);
	ALBEDO = mix(local_base,shade,UV.y);
}
