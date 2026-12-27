shader_type canvas_item;
render_mode unshaded;
varying vec4 sprite_tint;
void vertex() { sprite_tint=COLOR; }
void fragment() {
	vec2 uv = UV;
	vec4 source = texture(TEXTURE, uv) * sprite_tint;
	// Preserve the painted curved arch, jambs, sill and open door leaf.
	float arch = pow((uv.x-.505)/.302, 2.) + pow((uv.y-.378)/.184,2.);
	float top = uv.y < .378 ? 1.-smoothstep(.96,1.04,arch) : smoothstep(.197,.211,uv.x)*(1.-smoothstep(.785,.799,uv.x));
	float opening = top * (1.-smoothstep(.94,.955,uv.y)) * (1.-smoothstep(.575,.595,uv.x));
	COLOR = vec4(source.rgb,source.a*(1.-opening));
}
