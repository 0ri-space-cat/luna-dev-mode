shader_type canvas_item;
render_mode unshaded;
uniform sampler2D world_screen : hint_screen_texture, repeat_disable, filter_linear;
// Draw above the frozen world, below selection and HUD; drive elapsed independently of world time.
uniform float elapsed = 0.0;
uniform float strength : hint_range(0.0,1.0) = 1.0;
uniform float sweep_seconds : hint_range(0.5,4.0) = 1.82;
void fragment() {
	vec2 uv = SCREEN_UV;
	float center = mix(-0.09, 1.09, clamp(elapsed / sweep_seconds, 0.0, 1.0));
	float offset = (uv.y - center) * 29.0;
	float band = exp(-offset * offset) * (1.0 - step(sweep_seconds, elapsed));
	float y = uv.y / SCREEN_PIXEL_SIZE.y;
	float shift = band * (sin(y * 1.55 + elapsed * 25.0) * 5.0 + sin(y * 0.38 + elapsed * 14.0) * 4.0);
	float px = SCREEN_PIXEL_SIZE.x * strength;
	// A rapidly varying horizontal offset must not select an unpopulated mip level.
	vec3 scene = vec3(textureLod(world_screen, uv + vec2(px * (shift - band * 3.0),0),0.0).r,
	                 textureLod(world_screen, uv + vec2(px * shift,0),0.0).g,
	                 textureLod(world_screen, uv + vec2(px * (shift + band * 3.0),0),0.0).b);
	float stripes = (0.5 + 0.5 * sin(y * 1.256637)) * 0.055;
	scene = scene * (1.0 + strength * (vec3(0.02,0.043,0.095) + stripes)) + strength * (vec3(0.008,0.020,0.047) + band * vec3(0.025,0.04,0.06));
	COLOR = vec4(clamp(scene, 0.0, 1.0),1.0);
}
