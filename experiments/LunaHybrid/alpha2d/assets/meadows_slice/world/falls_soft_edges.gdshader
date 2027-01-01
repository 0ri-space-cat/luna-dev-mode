shader_type canvas_item;
render_mode unshaded;

// The authored cels contain opaque pieces of the backdrop. Blend only the
// outer few pixels of each cel into the matching painted ground below.
const vec2 FRAME_COUNT = vec2(4.0, 3.0);
const float FEATHER_PX = 5.0;

void fragment() {
	vec2 cell_uv = fract(UV * FRAME_COUNT);
	vec2 edge_distance = min(cell_uv, 1.0 - cell_uv) / (TEXTURE_PIXEL_SIZE * FRAME_COUNT);
	COLOR.a *= smoothstep(0.65, FEATHER_PX, min(edge_distance.x, edge_distance.y));
}
