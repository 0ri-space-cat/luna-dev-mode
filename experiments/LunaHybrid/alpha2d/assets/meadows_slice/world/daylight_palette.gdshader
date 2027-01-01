shader_type canvas_item;
// Art-direction grade before native 2D lighting. No screen overlay: the
// ordinary world retains local lights and the interface remains untouched.
uniform float night_mix : hint_range(0.0,1.0) = 0.0;
uniform float warmth : hint_range(0.0,1.0) = 0.0;
uniform bool waterfall = false;
const vec2 FRAME_COUNT = vec2(4.0,3.0);
const float FEATHER_PX = 5.0;
void fragment() {
	vec3 base = COLOR.rgb;
	float luma = dot(base,vec3(0.25,0.60,0.15));
	vec3 warm = clamp(vec3(base.r*.72+luma*.43+.02,
		base.g*.76+luma*.15, base.b*.58+luma*.23),vec3(0.0),vec3(1.0));
	vec3 moon = clamp(vec3(base.r*.22+luma*.24,
		base.g*.48+luma*.38,base.b*.48+luma*.95),vec3(0.0),vec3(1.0));
	COLOR.rgb = mix(mix(base,warm,warmth),moon,night_mix);
	if (waterfall) {
		// Exact feather contract from falls_soft_edges; all painted cels
		// and the underlying plate get the same chromatic grade.
		vec2 cell_uv = fract(UV*FRAME_COUNT);
		vec2 edge_distance = min(cell_uv,1.0-cell_uv)/(TEXTURE_PIXEL_SIZE*FRAME_COUNT);
		COLOR.a *= smoothstep(.65,FEATHER_PX,min(edge_distance.x,edge_distance.y));
	}
}
