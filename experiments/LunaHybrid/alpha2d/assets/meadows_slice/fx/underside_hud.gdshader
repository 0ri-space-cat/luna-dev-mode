shader_type canvas_item;
render_mode unshaded;
uniform sampler2D group_color : hint_screen_texture, repeat_disable, filter_linear;
uniform bool active=false;
uniform vec3 first_circle;
uniform vec3 second_circle;
float distance_to_field(vec2 p,vec3 f){
	return f.z>0.0?length(p-f.xy)-f.z:100000.;
}
void fragment(){
	vec4 hud=texture(group_color,SCREEN_UV);
	if(hud.a>.0001) hud.rgb/=hud.a;
	vec2 pixel=SCREEN_UV/SCREEN_PIXEL_SIZE;
	float distance=min(distance_to_field(pixel,first_circle),distance_to_field(pixel,second_circle));
	float mask=active?1.0-smoothstep(-1.,1.,distance):1.0;
	COLOR=vec4(hud.rgb,hud.a*mask);
}
