shader_type canvas_item;
#include "res://assets/meadows_slice/fx/lake_waterline.gdshaderinc"
#include "res://assets/meadows_slice/fx/remote_pigment.gdshaderinc"
#include "res://assets/meadows_slice/fx/pink_rain_mix.gdshaderinc"
varying float lake_world_y;
uniform float phase = 0.0;
void vertex() { VERTEX.y += lake_rise_offset; lake_world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y; }
void fragment() {
	vec4 c = COLOR;
	// Only the translucent pastel material shifts; dark outline and face do not.
	float bright = smoothstep(0.39, 0.77, max(c.r, max(c.g, c.b)));
	float t = sin(phase + UV.x * 2.4 - UV.y * 1.7);
	vec3 shifted = mix(c.rgb, t > 0.0 ? c.gbr : c.brg, abs(t) * 0.30 * bright);
	COLOR = vec4(rain_mix(remote_pigment(shifted), UV), c.a);
	COLOR = lake_water_occlusion(COLOR, lake_world_y);
}
