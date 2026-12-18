shader_type canvas_item;
render_mode unshaded;
uniform sampler2D group_color : hint_screen_texture, repeat_disable, filter_nearest;
uniform float amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 hud = texture(group_color, SCREEN_UV);
	if (hud.a > 0.0001) {
		hud.rgb /= hud.a;
	}
	float tone = dot(hud.rgb, vec3(0.28,0.58,0.14));
	vec3 hue = mix(vec3(0.07,0.20,0.31),vec3(0.72,0.95,1.0),smoothstep(0.0,1.0,tone));
	COLOR = vec4(mix(hud.rgb,hue,amount),hud.a);
}
