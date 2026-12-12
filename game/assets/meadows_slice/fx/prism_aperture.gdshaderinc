// One set of vertices for the plate, its bevel and the world-text aperture.
uniform float lens_zoom : hint_range(1.0, 3.2) = 1.0;

vec2 prism_point(vec2 relative, vec2 size) {
	vec2 pivot = vec2(0.5, 0.53);
	return (pivot + (relative - pivot) * lens_zoom) * size;
}

float prism_edge(vec2 a, vec2 b, vec2 p) {
	vec2 edge = b - a;
	vec2 relative = p - a;
	return (edge.x * relative.y - edge.y * relative.x) / length(edge);
}

vec3 prism_edges(vec2 uv, vec2 size) {
	vec2 tip = prism_point(vec2(0.49, 0.045), size);
	vec2 right = prism_point(vec2(0.960, 0.939), size);
	vec2 left = prism_point(vec2(0.047, 0.939), size);
	vec2 p = uv * size;
	return vec3(prism_edge(tip, right, p),
		prism_edge(right, left, p), prism_edge(left, tip, p));
}

float prism_aperture(vec3 edges) {
	return smoothstep(-0.75, 0.75, min(edges.x, min(edges.y, edges.z)));
}
