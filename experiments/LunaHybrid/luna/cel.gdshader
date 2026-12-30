shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

varying vec3 world_n;
varying vec3 base;
varying float fabric;
uniform vec4 fabric_tint : source_color = vec4(.57,.30,.76,1.);
uniform float recolor_strength = 0.0;
uniform float sleeve_detail : hint_range(0.0,1.0) = 1.0;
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
	float half_light = smoothstep(-.22, -.01, d);
	float sunlight = smoothstep(.48, .67, d);
	vec3 shade = mix(local_base * vec3(.64,.55,.72)+vec3(.019,.006,.020),local_base,half_light);
	shade = mix(shade,local_base*vec3(1.03,1.025,1.04)+vec3(.008,.006,.01),sunlight);
	// No glossy camera-dependent highlight: a clean drawn shade family.
	vec3 painted = mix(local_base,shade,UV.y);
	// A narrow geometric edge band, on the inside of the sleeve only.
	// Use a view-facing normal so the line follows the real posed surface,
	// not fixed front/back strokes that appear through the arm.
	float seam = smoothstep(.19,.62,UV2.y) * (1.-smoothstep(.12,.31,abs(normalize(NORMAL).z)));
	ALBEDO = mix(painted, vec3(.225,.105,.254), seam*sleeve_detail*.82);
}
