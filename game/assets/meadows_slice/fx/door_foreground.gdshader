shader_type canvas_item;
render_mode unshaded;
varying vec4 sprite_tint;
void vertex() { sprite_tint=COLOR; }
void fragment() {
	vec2 uv = UV;
	vec4 source = texture(TEXTURE, uv) * sprite_tint;
	// Compact door: slim rounded jambs, head, sill and narrow inward leaf.
	float x_mask=smoothstep(.094,.109,uv.x)*(1.-smoothstep(.80,.815,uv.x));
	float y_mask=smoothstep(.045,.065,uv.y)*(1.-smoothstep(.958,.976,uv.y));
	float opening=x_mask*y_mask;
	COLOR=vec4(source.rgb,source.a*(1.-opening));
}
