shader_type canvas_item;
render_mode unshaded;
uniform sampler2D world_screen : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	vec3 rgb = textureLod(world_screen, SCREEN_UV, 0.0).rgb;
	float depth = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 navy = vec3(0.018, 0.035, 0.082);
	vec3 outline = vec3(0.064, 0.186, 0.264);
	COLOR = vec4(mix(navy, outline, pow(depth, 1.42)), 1.0);
}
