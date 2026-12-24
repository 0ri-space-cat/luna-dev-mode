shader_type canvas_item;
render_mode unshaded;
#include "res://assets/meadows_slice/characters/knockdown/pose_palette.gdshaderinc"
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
    vec4 c = texture(TEXTURE,UV);
    c.rgb = pose_match(c.rgb,1);
    COLOR = c*tint;
}
