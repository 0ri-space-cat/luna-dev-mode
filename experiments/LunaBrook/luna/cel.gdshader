shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

varying vec3 world_n;
varying vec3 base;
void vertex() {
	world_n = MODEL_NORMAL_MATRIX * NORMAL;
	base = COLOR.rgb;
}
void fragment() {
	vec3 n = normalize(world_n);
	float d = dot(n, normalize(vec3(-.52, .78, .43)));
	// Broad cel bands. Tint the shadow instead of adding specular light.
	float half_light = smoothstep(-.24, -.09, d);
	float sunlight = smoothstep(.44, .57, d);
	vec3 shade = mix(base * vec3(.765,.71,.86)+vec3(.039,.015,.037),
	                 base * vec3(.972,.939,.99),half_light);
	shade = mix(shade,base*vec3(1.039,1.05,1.006)+vec3(.023,.011,.002),sunlight);
	float edge = 1.-smoothstep(.05,.35,abs(dot(normalize(NORMAL),VIEW)));
	shade += vec3(.072,.048,.022)*edge*smoothstep(.35,.8,d);
	ALBEDO = mix(base,shade,UV.y);
}
