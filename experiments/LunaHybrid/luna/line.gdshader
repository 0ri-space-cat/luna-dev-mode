shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform float stroke = 1.0;
uniform float sleeve_detail : hint_range(0.0,1.0) = 1.0;
void vertex(){
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vec4 pos = MODELVIEW_MATRIX * vec4(VERTEX,1.);
	float pixels_per_m = .5 * VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]);
	float pixels = clamp(pixels_per_m * .020,1.85,3.4);
	float inner = UV2.y * sleeve_detail;
	pos.xy += n.xy * (pixels / pixels_per_m) * UV.x * stroke * mix(1.0,.95,inner);
	// Larger depth offset keeps intersection seams behind the painted forms.
	float depth_offset = mix(.052+.025*(1.-UV.x), .012+.012*(1.-UV.x), UV2.x);
	// The sleeve/corpus join needs slightly nearer ink to remain visible
	// when its own expanded hull sits against the hoodie. Other ink is
	// byte-for-byte unchanged, including face and hair.
	pos.z -= mix(depth_offset,-.028,inner);
	POSITION = PROJECTION_MATRIX*pos;
}
void fragment(){
	if(UV.x<.025){discard;}
	vec3 ink = mix(vec3(.17,.088,.207),vec3(.245,.128,.255),UV2.x*.62);
	ALBEDO = mix(ink,vec3(.26,.143,.29),UV2.y*sleeve_detail*.25);
}
