shader_type canvas_item;
render_mode unshaded;
#include "res://alpha2d/assets/meadows_slice/characters/fox/motion_uv.gdshaderinc"

uniform sampler2D pose : filter_linear, repeat_disable;
uniform vec4 local_rect;
uniform vec4 texture_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 mirror_axes = vec2(0.0);
uniform vec4 ink : source_color = vec4(1.0);
uniform float stroke_width_px = 4.8;
uniform float edge_softness = 0.15;
uniform bool fox_motion = false;
// Separate visual mode for the GLOW ability. The normal hacking stroke is unchanged.
uniform bool glow_mode = false;
// Independent white status effect. Does not recolor the source sprite.
uniform bool spectral_mode = false;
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
	if (spectral_mode && center < 0.995) {
		float narrow = smoothstep(0.30,0.80,around(sample_at,stroke_width_px*0.52*x,stroke_width_px*0.52*y));
		float wide = smoothstep(0.08,0.90,around(sample_at,stroke_width_px*x,stroke_width_px*y));
		coverage=(narrow*.96+max(wide-narrow,0.0)*.26)*(1.0-center);
	} else if (glow_mode && center < 0.995) {
		// Nested soft falloffs follow alpha edges, including the animated tail.
		// No addition to the sprite's RGB and no radial disk on the floor.
		float rim = around(sample_at, stroke_width_px * 0.23 * x, stroke_width_px * 0.23 * y);
		float middle = max(rim, around(sample_at, stroke_width_px * 0.47 * x, stroke_width_px * 0.47 * y));
		float haze = max(middle, around(sample_at, stroke_width_px * 0.74 * x, stroke_width_px * 0.74 * y));
		float outer = max(haze, around(sample_at, stroke_width_px * x, stroke_width_px * y));
		float inner = smoothstep(0.10, 0.92, rim);
		float soft = smoothstep(0.10, 0.94, middle);
		float veil = smoothstep(0.03, 0.97, haze);
		float far = smoothstep(0.03, 0.97, outer);
		coverage = (0.92 * inner + 0.44 * max(soft-inner,0.0) + 0.21 * max(veil-soft,0.0) + 0.065 * max(far-veil,0.0)) * (1.0-center);
		vec3 hue = mix(vec3(1.0,0.88,0.52),ink.rgb,inner);
		COLOR = vec4(hue,coverage * ink.a);
	} else if (!glow_mode && center < 0.995) {
		float dilated = around(sample_at, stroke_width_px*x, stroke_width_px*y);
		coverage = smoothstep(0.5 - edge_softness, 0.5 + edge_softness, dilated);
	}
	if (!glow_mode || center >= 0.995) { COLOR = vec4(ink.rgb, coverage * ink.a); }
}
