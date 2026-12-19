shader_type canvas_item;
render_mode unshaded;
#include "res://assets/meadows_slice/characters/fox/motion_uv.gdshaderinc"

uniform sampler2D pose : filter_linear, repeat_disable;
uniform vec4 local_rect;
uniform vec4 texture_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 mirror_axes = vec2(0.0);
uniform vec4 ink : source_color = vec4(1.0);
uniform float stroke_width_px = 4.8;
uniform float edge_softness = 0.15;
uniform bool fox_motion = false;
uniform vec3 motion = vec3(0.0);
varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

float silhouette(vec2 uv) {
	if (min(uv.x, uv.y) < 0.0 || max(uv.x, uv.y) > 1.0) {
		return 0.0;
	}
	if (fox_motion) {
		uv = meadow_fox_motion_uv(uv, motion.x, motion.y, motion.z);
	}
	return texture(pose, texture_rect.xy + clamp(uv, vec2(0.0), vec2(1.0)) * texture_rect.zw).a;
}

// Twelve samples keep a thick, inked stroke round rather than cross-shaped.
float around(vec2 uv, vec2 x, vec2 y) {
	vec2 a = 0.8660254*x + 0.5*y;
	vec2 b = 0.5*x + 0.8660254*y;
	vec2 c = -0.5*x + 0.8660254*y;
	vec2 d = -0.8660254*x + 0.5*y;
	float axis = max(max(silhouette(uv+x), silhouette(uv-x)), max(silhouette(uv+y), silhouette(uv-y)));
	float first = max(max(silhouette(uv+a), silhouette(uv-a)), max(silhouette(uv+b), silhouette(uv-b)));
	float second = max(max(silhouette(uv+c), silhouette(uv-c)), max(silhouette(uv+d), silhouette(uv-d)));
	return max(axis, max(first, second));
}

void fragment() {
	vec2 sample_at = (local_pos-local_rect.xy) / local_rect.zw;
	sample_at = mix(sample_at, 1.0-sample_at, mirror_axes);
	vec2 x = dFdx(sample_at);
	vec2 y = dFdy(sample_at);
	float center = silhouette(sample_at);
	// One solid stroke, no halo. Only antialias the outer raster edge.
	float coverage = 0.0;
	if (center < 0.995) {
		float dilated = around(sample_at, stroke_width_px*x, stroke_width_px*y);
		coverage = smoothstep(0.5 - edge_softness, 0.5 + edge_softness, dilated);
	}
	COLOR = vec4(ink.rgb, coverage * ink.a);
}
