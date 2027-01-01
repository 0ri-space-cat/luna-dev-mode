shader_type canvas_item;
render_mode unshaded;

// A selection preview of the actual illustrated door, never another
// physical doorway. Keep its silhouette and detail while lightening the
// translucent fill so purple art does not turn muddy on yellow grass.
uniform bool legal = true;

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	vec3 tint = legal ? vec3(0.73, 0.84, 1.0) : vec3(1.0, 0.57, 0.66);
	vec2 pad = TEXTURE_PIXEL_SIZE * 2.0;
	float inner = min(min(texture(TEXTURE, UV + vec2(pad.x, 0.0)).a,
		texture(TEXTURE, UV - vec2(pad.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, pad.y)).a,
		texture(TEXTURE, UV - vec2(0.0, pad.y)).a));
	float edge = clamp(art.a - inner, 0.0, 1.0);
	vec3 base = mix(art.rgb, tint, legal ? 0.54 : 0.72);
	vec3 rim = legal ? vec3(0.78, 0.99, 1.0) : vec3(1.0, 0.69, 0.72);
	COLOR = vec4(mix(base, rim, edge), art.a * mix(legal ? 0.53 : 0.40, 0.92, edge));
}
