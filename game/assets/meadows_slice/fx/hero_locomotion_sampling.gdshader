shader_type canvas_item;
#include "res://assets/meadows_slice/fx/temporary_pigment.gdshaderinc"
#include "res://assets/meadows_slice/fx/remote_pigment.gdshaderinc"
#include "res://assets/meadows_slice/fx/pink_rain_mix.gdshaderinc"
#include "res://assets/meadows_slice/fx/hack_distortion_uv.gdshaderinc"
#include "res://assets/meadows_slice/fx/peek_head_noise.gdshaderinc"
#include "res://assets/meadows_slice/fx/lake_waterline.gdshaderinc"
uniform vec4 source_bounds = vec4(0.0,0.0,1.0,1.0);
// Only the registered iris of Oni's drawn palm cel. Clock comes from the
// physical encounter state rather than wall time; STOP and rewind agree.
uniform sampler2D encounter_eye_mask : filter_linear;
uniform float encounter_eye_mode = 0.0;
uniform float encounter_eye_clock = 0.0;
// Hand-illustrated closed-lens interiors, registered per actual source cel.
// No replacement of body, glasses rim, pose, or silhouette.
uniform sampler2D profile_lens_atlas : filter_linear, repeat_disable;
uniform bool profile_lens_closed = false;
uniform vec4 profile_lens_target = vec4(0.0,0.0,1.0,1.0);
uniform vec4 profile_lens_uv = vec4(0.0,0.0,1.0,1.0);
varying vec4 sprite_tint;
varying vec2 peek_world;
void vertex() { VERTEX.y += lake_rise_offset; sprite_tint = COLOR; peek_world = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy; }
void fragment() {
	vec2 native_sample_uv = UV;
	vec4 native_sample_bounds = source_bounds;
	#include "res://assets/meadows_slice/fx/native_source_sampling.gdshaderinc"
	vec2 local_uv = (UV-source_bounds.xy)/max(source_bounds.zw-source_bounds.xy,vec2(0.00001));
	if (profile_lens_closed && all(greaterThanEqual(local_uv,profile_lens_target.xy)) && all(lessThanEqual(local_uv,profile_lens_target.zw))) {
		vec2 q = (local_uv-profile_lens_target.xy)/max(profile_lens_target.zw-profile_lens_target.xy,vec2(0.00001));
		vec4 lens = texture(profile_lens_atlas,mix(profile_lens_uv.xy,profile_lens_uv.zw,q));
		native_color.rgb = mix(native_color.rgb,lens.rgb,lens.a);
	}
	COLOR = native_color * sprite_tint;
	COLOR.rgb = rain_mix(temporary_hero_pigment(remote_hero_pigment(COLOR.rgb)),local_uv);
	if (encounter_eye_mode > 0.5) {
		float iris = texture(encounter_eye_mask,local_uv).a;
		float line = smoothstep(0.46,0.58,fract(local_uv.y * 99.0 - encounter_eye_clock * 4.5));
		vec3 data = mix(vec3(0.09,0.36,0.95),vec3(0.10,0.96,1.0),line);
		vec3 success = mix(vec3(0.08,0.80,0.24),vec3(0.58,1.0,0.50),0.50+0.50*sin(encounter_eye_clock * 9.0));
		COLOR.rgb = mix(COLOR.rgb,(encounter_eye_mode < 1.5 ? data : success) * sprite_tint.rgb,iris*0.84);
	}
	COLOR = hack_blocks(COLOR,native_sample_uv,native_sample_bounds);
	COLOR = lake_water_occlusion(COLOR,peek_world.y);
	COLOR = peek_head_noise(COLOR,peek_world);
}
