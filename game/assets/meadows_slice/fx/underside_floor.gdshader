shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
varying vec3 terrain;

void vertex() {
	terrain = VERTEX;
}

float lattice(vec2 p, float period) {
	vec2 cell = p / period;
	vec2 line = abs(fract(cell + 0.5) - 0.5);
	vec2 edge = max(fwidth(cell), vec2(0.001));
	vec2 ink = 1.0 - smoothstep(edge * 0.30, edge * 1.15, line);
	return max(ink.x, ink.y);
}

void fragment() {
	vec3 slope = abs(normalize(cross(dFdx(terrain), dFdy(terrain))));
	bool bank = slope.y < 0.65;
	// The horizontal floor has a quieter minor grid; cliff divisions run
	// vertically along the rim rather than projecting the top grid through it.
	float fine = lattice(terrain.xz, 28.0);
	float major = lattice(terrain.xz, 112.0);
	if (bank) {
		float along_rim = (slope.x > 0.6 ? terrain.z : terrain.x);
		fine = lattice(vec2(along_rim, terrain.y * 0.7), 28.0);
		major = 0.0;
	}
	vec3 low = bank ? vec3(0.018, 0.088, 0.133) : vec3(0.031, 0.11, 0.19);
	vec3 teal = vec3(0.075, 0.42, 0.56);
	float depth_band = smoothstep(-42.0, 0.0, terrain.y);
	float far_fade = mix(0.68, 1.0, smoothstep(145.0, 540.0, terrain.z));
	ALBEDO = low + teal * (fine * (bank ? 0.31 : 0.16) + major * 0.23) * (0.34 + depth_band * 0.66) * far_fade;
	ALBEDO += vec3(0.013, 0.064, 0.075) * smoothstep(0.0, 14.0, terrain.y);
}
