shader_type canvas_item;
#include "res://assets/meadows_slice/fx/lake_waterline.gdshaderinc"
varying float lake_world_y;
render_mode unshaded;
uniform vec3 meadow_ambient = vec3(1.0);
#include "res://assets/meadows_slice/characters/knockdown/pose_palette.gdshaderinc"
varying vec4 tint;
void vertex() { VERTEX.y += lake_rise_offset; lake_world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y; tint = COLOR; }
void fragment() {
    vec4 c = texture(TEXTURE,UV);
    c.rgb = pose_match(c.rgb,1);
    COLOR = c*tint;
    COLOR.rgb *= meadow_ambient;
	COLOR = lake_water_occlusion(COLOR, lake_world_y);
}
