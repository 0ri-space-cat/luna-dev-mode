shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_with_hud : hint_screen_texture, repeat_disable, filter_nearest;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec3 original = textureLod(screen_with_hud, SCREEN_UV, 0.0).rgb;
	float gray = dot(original, vec3(.2126,.7152,.0722));
	COLOR = vec4(mix(original, vec3(gray), amount), 1.0);
}
