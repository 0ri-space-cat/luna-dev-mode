shader_type canvas_item;
#include "res://alpha2d/assets/meadows_slice/fx/temporary_pigment.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/remote_pigment.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/pink_rain_mix.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/hack_distortion_uv.gdshaderinc"
#include "res://alpha2d/assets/meadows_slice/fx/lake_waterline.gdshaderinc"
varying float lake_world_y;
render_mode unshaded;
uniform vec3 meadow_ambient = vec3(1.0);
#include "res://alpha2d/assets/meadows_slice/characters/knockdown/pose_palette.gdshaderinc"
varying vec4 tint;
void vertex() { VERTEX.y += lake_rise_offset; lake_world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y; tint = COLOR; }
void fragment() {
    vec2 native_sample_uv = UV;
    vec4 native_sample_bounds = vec4(0.0,0.0,1.0,1.0);
    #include "res://alpha2d/assets/meadows_slice/fx/native_source_sampling.gdshaderinc"
    vec4 c = native_color;
    c.rgb = pose_match(c.rgb,1);
    COLOR = c*tint;
    COLOR.rgb = rain_mix(temporary_hero_pigment(remote_hero_pigment(COLOR.rgb)), UV) * meadow_ambient;
	COLOR = hack_blocks(COLOR, native_sample_uv, native_sample_bounds);
	COLOR = lake_water_occlusion(COLOR, lake_world_y);
}
