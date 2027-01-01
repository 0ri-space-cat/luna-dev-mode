shader_type canvas_item;
render_mode unshaded;
// Authored celestial silhouettes reuse the current sprite's exact alpha;
// no second body or independent material state is created.
uniform vec4 echo_tint : source_color = vec4(0.70,0.87,1.0,1.0);
void fragment(){
	float a=COLOR.a;
	COLOR=vec4(echo_tint.rgb,a*echo_tint.a);
}
