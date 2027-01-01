shader_type canvas_item;
render_mode unshaded;
#include "res://alpha2d/assets/meadows_slice/fx/hack_distortion_uv.gdshaderinc"

uniform vec4 magic_tint : source_color = vec4(.93,.73,1.,1.);
uniform float phase = 0.0;
uniform float height_px = 256.0;
uniform float strength = 0.0;
uniform vec4 source_bounds = vec4(0.,0.,1.,1.);
varying float local_y;

void vertex() {
	local_y = 1.0 - clamp(VERTEX.y / max(height_px,1.0),0.0,1.0);
}
void fragment() {
	vec2 native_sample_uv = UV;
	vec4 native_sample_bounds = source_bounds;
	#include "res://alpha2d/assets/meadows_slice/fx/native_source_sampling.gdshaderinc"
	float a = native_color.a;
	float delta = abs(fract(local_y - phase + .5) - .5);
	float wave = 1.0 - smoothstep(.025,.20,delta);
	float glow = strength * (.085 + .40 * wave);
	COLOR = vec4(mix(magic_tint.rgb,vec3(1.),wave*.46),a*glow);
}
