shader_type canvas_item;
render_mode unshaded;
uniform sampler2D ordinary_view : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D underside_view : filter_linear, repeat_disable;
uniform sampler2D ordinary_plate : filter_linear, repeat_disable;
uniform vec3 camera_origin;
uniform vec3 camera_right;
uniform vec3 camera_up;
uniform vec3 camera_forward;
uniform vec2 camera_tangent;
uniform vec2 ordinary_origin;
uniform vec2 ordinary_zoom;
uniform vec3 wand_island;
uniform vec3 other_island;
uniform float phase : hint_range(0.0, 1.0);

float island_distance(vec2 p, vec3 island) {
	return island.z > 0.0 ? length(p - island.xy) - island.z : 100000.0;
}

void fragment() {
	vec2 centered = SCREEN_UV * 2.0 - 1.0;
	vec3 ray = camera_forward + camera_right * centered.x * camera_tangent.x
		- camera_up * centered.y * camera_tangent.y;
	vec3 simulation = texture(underside_view, SCREEN_UV).rgb;
	vec3 normal = texture(ordinary_view, SCREEN_UV).rgb;
	// Interpolate the sample coordinates, never two images. During the
	// change of camera a sprite or a rock must not acquire a ghost double.
	float reproject = smoothstep(0.72, 1.0, phase);
	vec2 pixel = SCREEN_UV / SCREEN_PIXEL_SIZE;
	vec2 flat_ground = (pixel - ordinary_origin) / ordinary_zoom;
	bool hits_plane = ray.y < -0.003;
	vec2 sample_ground = flat_ground;
	if (hits_plane) {
		vec3 ground = camera_origin - ray * (camera_origin.y / ray.y);
		sample_ground = mix(flat_ground, ground.xz, reproject);
	}
	float edge = min(island_distance(sample_ground, wand_island), island_distance(sample_ground, other_island));
	float below_horizon = hits_plane ? 1.0 : 1.0-reproject;
	float island = (1.0 - smoothstep(-8.0, 11.0, edge)) * below_horizon;
	float rim = (1.0 - smoothstep(0.0, 5.0, abs(edge))) * phase * below_horizon;
	vec2 ordinary_uv = (sample_ground * ordinary_zoom + ordinary_origin) * SCREEN_PIXEL_SIZE;
	bool on_screen = all(greaterThan(ordinary_uv, vec2(0.006))) && all(lessThan(ordinary_uv, vec2(0.994)));
	normal = on_screen ? texture(ordinary_view, ordinary_uv).rgb
		: texture(ordinary_plate, sample_ground / vec2(1280.0,720.0)).rgb;
	float curtain = max(island, 1.0 - smoothstep(0.0, 0.24, phase));
	COLOR = vec4(mix(simulation, normal, curtain) + rim * vec3(0.04, 0.17, 0.20), 1.0);
}
