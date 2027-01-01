// Compatibility adapter for physical loose items and native UI symbols.
// The actual sampling policy is shared with animated creatures.
vec2 native_sample_uv = UV;
vec4 native_sample_bounds = vec4(0.0, 0.0, 1.0, 1.0);
#include "res://alpha2d/assets/meadows_slice/fx/native_source_sampling.gdshaderinc"
vec4 ground_color = native_color;
