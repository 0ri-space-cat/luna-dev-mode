// A braced head enters the aperture as dissolving static, not behind a hard rectangle.
uniform float peek_noise_amount = 0.0;
uniform float peek_noise_side = 1.0;
uniform vec4 peek_edge_y;
uniform vec4 peek_edge_x;
uniform float peek_neck_y = 0.0;
uniform float peek_noise_tick = 0.0;
float peek_hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float peek_edge_at(float y) {
	if (y < peek_edge_y.y) return mix(peek_edge_x.x,peek_edge_x.y,clamp((y-peek_edge_y.x)/max(.01,peek_edge_y.y-peek_edge_y.x),0.0,1.0));
	if (y < peek_edge_y.z) return mix(peek_edge_x.y,peek_edge_x.z,clamp((y-peek_edge_y.y)/max(.01,peek_edge_y.z-peek_edge_y.y),0.0,1.0));
	return mix(peek_edge_x.z,peek_edge_x.w,clamp((y-peek_edge_y.z)/max(.01,peek_edge_y.w-peek_edge_y.z),0.0,1.0));
}

vec4 peek_head_noise(vec4 color, vec2 world_point) {
	if (peek_noise_amount > 0.0 && color.a > 0.0) {
		float depth = (world_point.x - peek_edge_at(world_point.y)) * peek_noise_side;
		float cranial = 1.0-smoothstep(peek_neck_y-5.0,peek_neck_y+9.0,world_point.y);
		float grain = peek_hash(floor(world_point/2.5)+vec2(floor(peek_noise_tick*15.0)*73.13));
		float threshold = depth + 5.0*(grain-.5);
		float whitening = cranial*peek_noise_amount*smoothstep(-8.0,8.0,threshold);
		vec3 noise = vec3(.73+floor(grain*6.0)*.054);
		color.rgb = mix(color.rgb,noise,whitening);
		color.a *= 1.0 - cranial*peek_noise_amount*smoothstep(2.0,20.0,threshold);
	}
	return color;
}
