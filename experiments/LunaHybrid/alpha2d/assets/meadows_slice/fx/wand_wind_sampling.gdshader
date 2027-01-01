shader_type canvas_item;
#include "res://alpha2d/assets/meadows_slice/fx/temporary_pigment.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/remote_pigment.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/pink_rain_mix.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/hack_distortion_uv.gdshaderinc"

// The wand cel is oriented from the registered tip to the true projected
// endpoint. Its lateral ribbons can otherwise overshoot a close wall;
// clip in world space against the physical forward plane, not its UVs.
uniform vec2 wind_clip_point = vec2(0.0);
uniform vec2 wind_clip_direction = vec2(1.0,0.0);
varying vec4 sprite_tint;
varying vec2 wind_world_point;
void vertex() {
	sprite_tint = COLOR;
	wind_world_point = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}
void fragment() {
	#include "res://alpha2d/assets/meadows_slice/fx/ground_item_sampling.gdshaderinc"
	COLOR = ground_color * sprite_tint;
	COLOR.rgb = rain_mix(temporary_hero_pigment(remote_hero_pigment(COLOR.rgb)), UV);
	COLOR = hack_blocks(COLOR, native_sample_uv, native_sample_bounds);
	float forward_distance = dot(wind_world_point-wind_clip_point,wind_clip_direction);
	COLOR.a *= 1.0-smoothstep(-0.75,0.0,forward_distance);
}
