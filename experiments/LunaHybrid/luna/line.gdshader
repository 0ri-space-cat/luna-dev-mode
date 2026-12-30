shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform float stroke = 1.0;
void vertex(){
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vec4 pos = MODELVIEW_MATRIX * vec4(VERTEX,1.);
	float pixels_per_m = .5 * VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]);
	float pixels = clamp(pixels_per_m * .021,2.1,3.8);
	pos.xy += n.xy * (pixels / pixels_per_m) * UV.x * stroke;
	pos.z -= (.016+.012*(1.-UV.x));
	POSITION = PROJECTION_MATRIX*pos;
}
void fragment(){
	if(UV.x<.025){discard;}
	ALBEDO = vec3(.176,.095,.218);
}
