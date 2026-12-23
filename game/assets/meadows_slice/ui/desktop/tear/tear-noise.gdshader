shader_type canvas_item;
render_mode unshaded;
uniform bool reverse = false;
uniform sampler2D wallpaper : filter_linear, repeat_disable;
float hash(vec2 p) {
	return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);
}
void fragment() {
	vec4 art=texture(TEXTURE,UV);
	float hi=max(max(art.r,art.g),art.b);
	float lo=min(min(art.r,art.g),art.b);
	float core=smoothstep(.55,.75,lo)*(1.0-smoothstep(.10,.29,hi-lo));
	float grain=hash(floor(UV*vec2(260.,160.))+floor(TIME*24.)*vec2(1.7,2.1));
	vec3 static_color=clamp(art.rgb+(grain-.5)*.24,0.,1.);
	vec3 window_color=texture(wallpaper,UV).rgb;
	COLOR=vec4(mix(art.rgb,reverse?window_color:static_color,core),art.a)*COLOR;
}
