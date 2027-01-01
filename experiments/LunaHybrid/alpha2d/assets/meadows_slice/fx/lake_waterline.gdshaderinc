// World-space water occlusion; no sprite repainting or rescaling.
uniform bool lake_wading = false;
uniform float lake_waterline_y = 0.0;
uniform float lake_rise_offset = 0.0;
vec4 lake_water_occlusion(vec4 source, float world_y) {
	if (!lake_wading) { return source; }
	float distance_to_surface = world_y - lake_waterline_y;
	float edge = max(fwidth(distance_to_surface), 0.6);
	// A narrow surface transition hides the immersed silhouette, preserving
	// the original palette and contours above the water.
	float submerged = smoothstep(-edge, edge * 2.2, distance_to_surface);
	// A trace of cool refracted color just below the surface, then opaque
	// water. The submerged portion never looks like a second ghost sprite.
	float transmission = 0.21 * exp(-max(distance_to_surface, 0.0) / 8.0);
	source.rgb = mix(source.rgb, vec3(0.10, 0.56, 0.73), submerged * 0.72);
	source.a *= mix(1.0, transmission, submerged);
	return source;
}
