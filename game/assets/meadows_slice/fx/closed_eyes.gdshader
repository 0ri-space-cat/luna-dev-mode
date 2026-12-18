shader_type canvas_item;
render_mode unshaded;
uniform sampler2D world_screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// Keep edges readable and the blur proportional to the view, not monitor DPI.
	vec2 ray = SCREEN_PIXEL_SIZE * (0.0022 / SCREEN_PIXEL_SIZE.y) * amount;
	vec3 world = textureLod(world_screen, SCREEN_UV, 0.0).rgb;
	vec3 soft = world * 0.48;
	soft += textureLod(world_screen, SCREEN_UV + vec2(ray.x, 0.0), 0.0).rgb * 0.13;
	soft += textureLod(world_screen, SCREEN_UV - vec2(ray.x, 0.0), 0.0).rgb * 0.13;
	soft += textureLod(world_screen, SCREEN_UV + vec2(0.0, ray.y), 0.0).rgb * 0.13;
	soft += textureLod(world_screen, SCREEN_UV - vec2(0.0, ray.y), 0.0).rgb * 0.13;
	float luminance = dot(soft, vec3(0.2126, 0.7152, 0.0722));
	COLOR = vec4(mix(world, vec3(luminance), amount), 1.0);
}
