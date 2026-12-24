shader_type canvas_item;
render_mode unshaded;
uniform vec3 meadow_ambient = vec3(1.0);
#include "res://assets/meadows_slice/characters/knockdown/pose_palette.gdshaderinc"
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
    vec4 c = texture(TEXTURE,UV);
    c.rgb = pose_match(c.rgb,1);
    COLOR = c*tint;
    COLOR.rgb *= meadow_ambient;
}
