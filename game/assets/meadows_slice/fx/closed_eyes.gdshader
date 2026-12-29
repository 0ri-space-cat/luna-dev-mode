shader_type canvas_item;
render_mode unshaded;
uniform sampler2D world_screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
// In normalized viewport coordinates; may lie outside a locked camera.
uniform vec2 focus_uv = vec2(0.5);
uniform float focus_radius : hint_range(0.1, 0.4) = 0.20;
uniform float edge_softness : hint_range(0.02, 0.2) = 0.075;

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
	// Circular in screen pixels rather than stretched by the viewport.
	// At amount=0 even the furthest corner is entirely visible.
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 distance_from_focus = (SCREEN_UV - focus_uv) * aspect;
	vec2 far_corner = max(abs(focus_uv), abs(vec2(1.0) - focus_uv)) * aspect;
	float full_radius = length(far_corner) + edge_softness;
	float radius = mix(full_radius, focus_radius, amount);
	float darkness = smoothstep(radius, radius + edge_softness, length(distance_from_focus));
	vec3 grey = mix(world, vec3(luminance), amount);
	COLOR = vec4(mix(grey, vec3(0.014), darkness), 1.0);
}
