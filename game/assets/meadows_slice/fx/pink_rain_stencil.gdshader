shader_type canvas_item;
uniform vec4 ink = vec4(1.0,0.44,0.76,1.0);
uniform vec2 ink_rows = vec2(0.0,1.0);
void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	float edge = 0.003;
	float active = smoothstep(ink_rows.x-edge,ink_rows.x,UV.y)
		* (1.0-smoothstep(ink_rows.y,ink_rows.y+edge,UV.y));
	COLOR = vec4(ink.rgb, texel.a * active);
}
