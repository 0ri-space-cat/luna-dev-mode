shader_type canvas_item;
#include "res://assets/meadows_slice/fx/temporary_pigment.gdshaderinc"
#include "res://assets/meadows_slice/fx/hack_distortion_uv.gdshaderinc"
#include "res://assets/meadows_slice/fx/lake_waterline.gdshaderinc"
#include "res://assets/meadows_slice/fx/pink_rain_mix.gdshaderinc"
#include "res://assets/meadows_slice/fx/remote_pigment.gdshaderinc"
render_mode unshaded;
uniform vec3 meadow_ambient = vec3(1.0);
uniform vec2 cel_y = vec2(0.0, 620.0);
uniform vec3 crown_delta = vec3(0.0);
uniform vec3 fabric_delta = vec3(0.0);
uniform vec3 trim_delta = vec3(0.0);
uniform bool vortex_hair = false;
uniform vec3 hair_delta = vec3(0.0);
uniform vec3 shorts_delta = vec3(0.0);
uniform vec3 skin_delta = vec3(0.0);
uniform vec3 ink_delta = vec3(0.0);
// Per-motion finishing; source atlas geometry and UVs stay intact.
uniform float ink_finish : hint_range(0.0, 1.0) = 0.0;
uniform float edge_clarity : hint_range(0.0, 1.0) = 0.0;
uniform float line_relief : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cel_uv_bounds = vec4(0.0, 0.0, 1.0, 1.0);
uniform float ground_cleanup : hint_range(0.0, 1.0) = 0.0;

float tone(vec3 rgb) {
	return dot(rgb, vec3(0.25, 0.60, 0.15));
}

uniform float outer_inset = 0.0;
uniform float outline_taper : hint_range(0.0, 1.0) = 0.0;

vec4 taper_outer_outline(vec4 c, vec4 outer, vec4 pigment) {
	float center = tone(c.rgb);
	float contrast = tone(pigment.rgb) - center;
	// Move only the inner shoulder, past the dark outer edge. No alpha,
	// registration, broad pigment, deep interior, or across-cel sampling.
	float shoulder = smoothstep(.62, .99, outer.a) * smoothstep(.94, .999, c.a);
	float dark = 1.0 - smoothstep(.28, .54, center);
	float fill = smoothstep(.15, .29, contrast) * smoothstep(.94, .999, pigment.a);
	c.rgb = mix(c.rgb, pigment.rgb, outline_taper * .77 * shoulder * dark * fill);
	return c;
}

vec4 refine_line(vec4 c, vec4 n, vec4 s, vec4 e, vec4 w, float amount) {
	// Use a four-way, sub-texel footprint instead of a blur/sharpen pass over
	// the character. Avoid RGB from transparent padding and keep the stroke core.
	float luma = tone(c.rgb);
	vec4 edge = vec4(tone(n.rgb), tone(s.rgb), tone(e.rgb), tone(w.rgb)) - luma;
	vec4 candidates = smoothstep(vec4(0.045), vec4(0.22), edge)
		* smoothstep(vec4(0.62), vec4(0.94), vec4(n.a, s.a, e.a, w.a));
	float aggregate = dot(candidates, vec4(1.0));
	vec3 pigment = (n.rgb * candidates.x + s.rgb * candidates.y + e.rgb * candidates.z
		+ w.rgb * candidates.w) / max(aggregate, 0.0001);
	float shoulder = smoothstep(0.065, 0.18, luma) * (1.0 - smoothstep(0.24, 0.43, luma))
		* smoothstep(0.48, 0.95, c.a);
	c.rgb = mix(c.rgb, pigment, 0.52 * amount * shoulder * min(aggregate, 1.0));
	c.a = mix(c.a, smoothstep(0.12, 0.88, c.a), 0.48 * amount);
	return c;
}

vec4 balance_edges(vec4 c, vec4 n, vec4 s, vec4 e, vec4 w) {
	vec4 opacity = vec4(n.a, s.a, e.a, w.a);
	vec4 weights = smoothstep(vec4(0.46), vec4(0.93), opacity);
	float total = dot(weights, vec4(1.0));
	vec3 average = (n.rgb * weights.x + s.rgb * weights.y + e.rgb * weights.z
		+ w.rgb * weights.w) / max(total, 0.001);
	vec4 contrast = vec4(tone(n.rgb), tone(s.rgb), tone(e.rgb), tone(w.rgb)) - tone(c.rgb);
	// Stronger interior contrast on soft drawings, not on nearly transparent fringes.
	float interior = smoothstep(0.73, 0.98, c.a);
	vec3 high = max(c.rgb, max(max(mix(c.rgb,n.rgb,weights.x), mix(c.rgb,s.rgb,weights.y)),
	                          max(mix(c.rgb,e.rgb,weights.z), mix(c.rgb,w.rgb,weights.w))));
	vec3 low = min(c.rgb, min(min(mix(c.rgb,n.rgb,weights.x), mix(c.rgb,s.rgb,weights.y)),
	                         min(mix(c.rgb,e.rgb,weights.z), mix(c.rgb,w.rgb,weights.w))));
	// Only sharpen an actual line transition. The same high-pass on near-flat
	// pigment amplifies WebP/raster grain on cheeks, fabric and the hat crown.
	float edge_span = tone(high) - tone(low);
	float edge_signal = smoothstep(0.07, 0.23, edge_span);
	c.rgb = clamp(c.rgb + (c.rgb - average) * edge_clarity * 1.3 * interior
		* edge_signal * step(0.8,total), low, high);
	// Pull only the inner shoulder of heavy ink toward the neighboring fill.
	// Keep the outer alpha and the core of wide dark regions.
	vec4 light = smoothstep(vec4(0.08), vec4(0.31), contrast) * weights;
	float rim = dot(light, vec4(1.0));
	vec3 pigment = (n.rgb * light.x + s.rgb * light.y + e.rgb * light.z
		+ w.rgb * light.w) / max(rim, 0.001);
	float ink = 1.0 - smoothstep(0.16, 0.39, tone(c.rgb));
	c.rgb = mix(c.rgb, pigment, line_relief * 0.58 * ink * interior * min(rim, 1.0));
	// Tighten a long alpha ramp about its midpoint. This leaves coverage at
	// alpha=.5 fixed and doesn't erode silhouettes or fine separated wand details.
	c.a = mix(c.a, smoothstep(0.14, 0.86, c.a), edge_clarity * 0.56);
	return c;
}

float span(float t, float lo0, float lo1, float hi0, float hi1) {
	return smoothstep(lo0, lo1, t) * (1.0 - smoothstep(hi0, hi1, t));
}
// One art-direction grade for every Luna pose, after per-cel matching.
// Operates on unpremultiplied sRGB; masks are soft and atlas-position agnostic.
uniform float luna_vivid : hint_range(0.0, 1.0) = 1.0;

vec3 grade_luna(vec3 base, float opacity) {
	vec3 px = base * 255.0;
	float r = px.r, g = px.g, b = px.b;
	float mid = span(r, 54., 96., 206., 233.);
	float violet = mid * smoothstep(6., 23., b-r)
		* smoothstep(27., 55., min(r, b)-g) * smoothstep(85., 144., b);
	float pink = smoothstep(160., 219., r) * span(r-b, -2., 12., 70., 95.)
		* smoothstep(10., 33., b-g) * (1.0-smoothstep(212., 241., g));
	float skin = smoothstep(186., 226., r) * span(r-g, 10., 26., 69., 94.)
		* span(g-b, 3., 12., 40., 58.) * smoothstep(132., 176., b);
	vec3 lift = violet * vec3(9., 5., 16.) + pink * vec3(3., -4., 7.) + skin * vec3(3., 1., 6.);
	float mask = smoothstep(.40, .90, opacity) * luna_vivid;
	return clamp(base + (lift * mask / 255.0), vec3(0.0), vec3(1.0));
}

// Secondary idle motion is local in texture pixels, not a rescale of the pose.
uniform float idle_phase = 0.0;
uniform float idle_weight = 0.0;
uniform vec2 idle_hair_a = vec2(0.0);
uniform vec2 idle_hair_b = vec2(0.0);
uniform vec4 lens_a = vec4(0.0);
uniform vec4 lens_b = vec4(0.0);

// Use cel space after idle motion so the rim never moves relative to the lid.
vec3 closed_lid(vec3 original, vec2 point, vec4 lens) {
	if (lens.z <= 0.0) { return original; }
	vec2 q = (point - lens.xy) / lens.zw;
	float coverage = 1.0 - smoothstep(0.84, 1.0, length(q));
	float arc = abs(q.y - 0.16 + 0.31 * q.x * q.x);
	float ink = (1.0 - smoothstep(0.08, 0.23, arc)) * (1.0 - smoothstep(0.60, 0.87, abs(q.x)));
	vec3 lid = mix(vec3(1.0, 0.86, 0.84), vec3(0.14, 0.045, 0.20), ink);
	return mix(original, lid, coverage);
}
uniform vec2 idle_chest = vec2(0.0);
// The frame stays whole; only the head's drawing proportions are registered
// to the neutral cel. This transform is identity before the wrist/tip rows.
uniform vec2 head_source = vec2(0.0);
uniform vec2 head_target = vec2(0.0);
uniform vec2 head_scale = vec2(1.0);
uniform vec2 head_fade = vec2(97.0,117.0);

float idle_falloff(vec2 p, vec2 c, vec2 radii) {
	return 1.0 - smoothstep(0.14, 1.0, length((p - c) / radii));
}

// Only portal proxy cels set these. The original Luna keeps her full silhouette.
uniform bool portal_floor_clip = false;
uniform vec2 portal_center;
uniform vec2 portal_radii;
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
varying vec2 portal_world;

void vertex() { VERTEX.y += lake_rise_offset;
	portal_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 sample_uv = UV;
	vec2 at = UV / TEXTURE_PIXEL_SIZE;
	if (at.y < head_fade.y) {
		vec2 matched = head_source + (at - head_target) / head_scale;
		sample_uv = mix(UV, matched * TEXTURE_PIXEL_SIZE,
			1.0 - smoothstep(head_fade.x, head_fade.y, at.y));
	}
	if (idle_weight > 0.0) {
		vec2 p = UV / TEXTURE_PIXEL_SIZE;
		float a = idle_falloff(p, idle_hair_a, vec2(23.0, 25.0));
		float b = idle_falloff(p, idle_hair_b, vec2(17.0, 21.0));
		float breath = idle_falloff(p, idle_chest, vec2(24.0, 21.0));
		vec2 drift = 2.45 * a * vec2(sin(idle_phase * 2.15), 0.60 * cos(idle_phase * 1.73));
		drift += 1.5 * b * vec2(sin(idle_phase * 2.08 + 1.5), 0.58 * cos(idle_phase * 1.81 + 1.1));
		float upper = 1.0 - smoothstep(124.0, 219.0, p.y);
		drift.x += 1.25 * upper * sin(idle_phase * 1.65);
		drift += 0.95 * a * vec2(sin(idle_phase * 2.15), cos(idle_phase * 1.73));
		drift.y -= 1.08 * breath * sin(idle_phase * 1.65);
		vec2 dist = min(p, (1.0 - UV) / TEXTURE_PIXEL_SIZE);
		float edge = smoothstep(0.0, 3.0, min(dist.x, dist.y));
		sample_uv -= drift * TEXTURE_PIXEL_SIZE * (idle_weight * edge);
	}
	vec2 native_sample_uv = sample_uv;
	vec4 native_sample_bounds = cel_uv_bounds;
	#include "res://assets/meadows_slice/fx/native_source_sampling.gdshaderinc"
	vec4 c = native_color;
	sample_uv = native_sample_uv;
	if (ink_finish > 0.0 && c.a > 0.0) {
		vec2 tap = TEXTURE_PIXEL_SIZE * 0.90;
		float filtered_alpha = c.a;
		c = refine_line(c,
			texture(TEXTURE, sample_uv - vec2(0.0, tap.y)),
			texture(TEXTURE, sample_uv + vec2(0.0, tap.y)),
			texture(TEXTURE, sample_uv + vec2(tap.x, 0.0)),
			texture(TEXTURE, sample_uv - vec2(tap.x, 0.0)), ink_finish);
		c.a = mix(c.a, filtered_alpha, smoothstep(4.0, 12.0, native_footprint));
	}
	if ((edge_clarity > 0.0 || line_relief > 0.0) && c.a > 0.0) {
		vec2 tap = TEXTURE_PIXEL_SIZE * 1.38;
		vec2 lo = cel_uv_bounds.xy + TEXTURE_PIXEL_SIZE * 0.5;
		vec2 hi = cel_uv_bounds.zw - TEXTURE_PIXEL_SIZE * 0.5;
		float filtered_alpha = c.a;
		c = balance_edges(c,
			texture(TEXTURE, clamp(sample_uv - vec2(0.0,tap.y),lo,hi)),
			texture(TEXTURE, clamp(sample_uv + vec2(0.0,tap.y),lo,hi)),
			texture(TEXTURE, clamp(sample_uv + vec2(tap.x,0.0),lo,hi)),
			texture(TEXTURE, clamp(sample_uv - vec2(tap.x,0.0),lo,hi)));
		c.a = mix(c.a, filtered_alpha, smoothstep(4.0, 12.0, native_footprint));
	}
	if (idle_weight > 0.0 && lens_a.z > 0.0) {
		vec2 point = sample_uv / TEXTURE_PIXEL_SIZE;
		c.rgb = closed_lid(closed_lid(c.rgb, point, lens_a), point, lens_b);
	}
	vec3 matte_rgb = c.rgb * 255.0;
	if (outline_taper > 0.0 && c.a > 0.94) {
		vec2 lo = cel_uv_bounds.xy + TEXTURE_PIXEL_SIZE * .5;
		vec2 hi = cel_uv_bounds.zw - TEXTURE_PIXEL_SIZE * .5;
		// Finite-difference alpha normal only points inward near a boundary.
		vec2 dx = vec2(2.15 * TEXTURE_PIXEL_SIZE.x, 0.0);
		vec2 dy = vec2(0.0, 2.15 * TEXTURE_PIXEL_SIZE.y);
		vec2 grad = vec2(
			texture(TEXTURE, clamp(sample_uv+dx,lo,hi)).a - texture(TEXTURE, clamp(sample_uv-dx,lo,hi)).a,
			texture(TEXTURE, clamp(sample_uv+dy,lo,hi)).a - texture(TEXTURE, clamp(sample_uv-dy,lo,hi)).a);
		float norm = length(grad);
		if (norm >= 0.16) {
			vec2 inward = (grad / norm) * TEXTURE_PIXEL_SIZE;
			vec4 outer = texture(TEXTURE, clamp(sample_uv - inward * 0.73, lo, hi));
			vec4 pigment = texture(TEXTURE, clamp(sample_uv + inward * 1.10, lo, hi));
			c = taper_outer_outline(c, outer, pigment);
		}
	}
	vec3 rgb = c.rgb * 255.0;
	float y = clamp((UV.y / TEXTURE_PIXEL_SIZE.y - cel_y.x) / max(cel_y.y - cel_y.x, 1.0), 0.0, 1.0);
	float r = rgb.r, g = rgb.g, b = rgb.b;
	// Suppress the desaturated grey ground matte on imported motion cels.
	// Deep plum outline, lilac shoes and bright soles are outside this mask.
	// Use the original color before taper, so thinning the ink never
	// changes alpha or the existing ground mask.
	float matte = span(matte_rgb.g,49.,69.,101.,121.)
		* (1.0 - smoothstep(13.,29.,abs(matte_rgb.r-matte_rgb.g)))
		* (1.0 - smoothstep(19.,34.,abs(matte_rgb.b-matte_rgb.g))) * smoothstep(.91,.97,y);
	c.a *= 1.0 - ground_cleanup * matte;
	float violet = span(r, 46., 87., 195., 222.) * span(b-r, 7., 23., 75., 103.)
		* smoothstep(18., 44., b-g) * smoothstep(67., 121., b);
	float top = 1.0-smoothstep(.26,.39,y);
	float crown = violet*top;
	float fabric = violet*(1.0-top);
	float rose = smoothstep(152.,189.,r) * smoothstep(4.,11.,r-b) * smoothstep(9.,24.,b-g)
		* smoothstep(110.,153.,b) * (1.0-smoothstep(213.,241.,g));
	float trim = rose*(1.0-smoothstep(.235,.31,y))*(1.0-smoothstep(148.,175.,g));
	float hair = rose*smoothstep(.17,.28,y)*(1.0-smoothstep(.51,.62,y))*(vortex_hair ? smoothstep(110.,139.,g) : smoothstep(132.,168.,g));
	float shorts = rose*smoothstep(.56,.66,y)*(1.0-smoothstep(.75,.85,y));
	float skin = smoothstep(172.,221.,r)*smoothstep(6.,16.,r-g)*span(g-b,5.,14.,54.,75.)*smoothstep(117.,147.,b);
	float ink = (1.0-smoothstep(44.,79.,r))*(1.0-smoothstep(28.,48.,g))*(1.0-smoothstep(64.,96.,b))*smoothstep(-2.,8.,b-r);
	float protect_edge = smoothstep(.37,.80,c.a);
	vec3 delta = crown*crown_delta+fabric*fabric_delta+trim*trim_delta+hair*hair_delta+shorts*shorts_delta+skin*skin_delta+ink*ink_delta;
	c.rgb = clamp((rgb + delta*protect_edge/max(1.0,(crown+fabric+trim+hair+shorts+skin+ink)*protect_edge))/255.0, 0.0, 1.0);
	c.rgb = grade_luna(c.rgb, c.a);
	// Move only the outside coverage boundary. Sample along the alpha
	// normal, leaving interior strokes, solid fills and RGB untouched.
	if (outer_inset > 0.0 && c.a > 0.0 && tone(c.rgb) < 0.30) {
		vec2 dx = vec2(TEXTURE_PIXEL_SIZE.x, 0.);
		vec2 dy = vec2(0., TEXTURE_PIXEL_SIZE.y);
		vec2 normal = vec2(texture(TEXTURE,UV+dx).a - texture(TEXTURE,UV-dx).a,
			texture(TEXTURE,UV+dy).a - texture(TEXTURE,UV-dy).a);
		if (length(normal) > 0.02) {
			vec2 step_uv = normalize(normal) * TEXTURE_PIXEL_SIZE;
			float inner = texture(TEXTURE,UV + step_uv).a;
			float outer = texture(TEXTURE,UV - step_uv*outer_inset).a;
			c.a = mix(c.a, min(c.a,outer), smoothstep(.60,.99,inner));
		}
	}
	COLOR = c;
	COLOR.rgb = rain_mix(temporary_hero_pigment(remote_hero_pigment(COLOR.rgb)), UV) * meadow_ambient;
	if (portal_floor_clip) {
		float x = (portal_world.x - portal_center.x) / portal_radii.x;
		float rim_y = portal_center.y + portal_radii.y * sqrt(max(0.0, 1.0 - x*x));
		float distance_to_rim = portal_world.y - rim_y;
		float aa = max(fwidth(distance_to_rim) * 0.55, 0.15);
		COLOR.a *= 1.0 - smoothstep(-aa, aa, distance_to_rim);
	}
	COLOR = hack_blocks(COLOR, native_sample_uv, native_sample_bounds);
	COLOR = lake_water_occlusion(COLOR, portal_world.y);
	if (peek_noise_amount > 0.0 && COLOR.a > 0.0) {
		float depth = (portal_world.x - peek_edge_at(portal_world.y)) * peek_noise_side;
		float cranial = 1.0-smoothstep(peek_neck_y-5.0,peek_neck_y+9.0,portal_world.y);
		float grain = peek_hash(floor(portal_world/2.5)+vec2(floor(peek_noise_tick*15.0)*73.13));
		float threshold = depth + 5.0*(grain-.5);
		float whitening = cranial*peek_noise_amount*smoothstep(-8.0,8.0,threshold);
		vec3 noise = vec3(.73+floor(grain*6.0)*.054);
		COLOR.rgb = mix(COLOR.rgb,noise,whitening);
		COLOR.a *= 1.0 - cranial*peek_noise_amount*smoothstep(2.0,20.0,threshold);
	}
}
