shader_type canvas_item;
render_mode unshaded;
#include "res://assets/meadows_slice/characters/fox/motion_uv.gdshaderinc"

uniform sampler2D pose : filter_linear, repeat_disable;
uniform vec4 local_rect;
uniform vec4 texture_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 mirror_axes = vec2(0.0);
uniform vec4 ink : source_color = vec4(1.0);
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

float around(vec2 uv, vec2 x, vec2 y) {
	return max(max(max(silhouette(uv+x), silhouette(uv-x)), max(silhouette(uv+y), silhouette(uv-y))),
		max(max(silhouette(uv+(x+y)*0.707107), silhouette(uv-(x+y)*0.707107)),
			max(silhouette(uv+(x-y)*0.707107), silhouette(uv-(x-y)*0.707107))));
}

void fragment() {
	vec2 sample_at = (local_pos-local_rect.xy) / local_rect.zw;
	sample_at = mix(sample_at, 1.0-sample_at, mirror_axes);
	vec2 x = dFdx(sample_at);
	vec2 y = dFdy(sample_at);
	float center = silhouette(sample_at);
	// Opaque pixels will be fully occluded by the unchanged source sprite.
	float coverage = 0.0;
	if (center < 0.995) {
		float core = smoothstep(0.11, 0.67, around(sample_at, 2.0*x, 2.0*y));
		float halo = smoothstep(0.15, 0.65, around(sample_at, 3.2*x, 3.2*y));
		coverage = (0.90*core + 0.24*(halo-core)) * (1.0-center);
	}
	COLOR = vec4(mix(ink.rgb, vec3(1.0), 0.10), coverage);
}
