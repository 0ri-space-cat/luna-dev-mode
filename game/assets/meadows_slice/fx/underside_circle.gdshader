shader_type canvas_item;
render_mode unshaded;
uniform sampler2D ordinary_view : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D underside_view : filter_linear, repeat_disable;
uniform vec3 first_circle;
uniform vec3 second_circle;
float distance_to_field(vec2 p,vec3 f){
	return f.z>0.0?length(p-f.xy)-f.z:100000.;
}
void fragment(){
	vec2 pixel=SCREEN_UV/SCREEN_PIXEL_SIZE;
	float distance=min(distance_to_field(pixel,first_circle),distance_to_field(pixel,second_circle));
	float original=1.0-smoothstep(-1.0,1.0,distance);
	float rim=(1.-smoothstep(.5,2.4,abs(distance)))*(.55+.16*sin(TIME*3.+pixel.x*.026+pixel.y*.025));
	vec3 underside=texture(underside_view,SCREEN_UV).rgb;
	vec3 normal=texture(ordinary_view,SCREEN_UV).rgb;
	COLOR=vec4(mix(underside,normal,original)+rim*vec3(.10,.23,.25),1.);
}
