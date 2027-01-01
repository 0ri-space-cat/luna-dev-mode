shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform sampler2D source_sheet : source_color, filter_linear, repeat_disable;
uniform vec4 sheet_region = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool mirrored = false;

float intensity(vec3 col) {
	return dot(col, vec3(0.299, 0.587, 0.114));
}

vec4 body(vec2 at) {
	return texture(source_sheet, clamp(at, sheet_region.xy, sheet_region.xy + sheet_region.zw));
}

void fragment() {
	vec2 t = vec2(mirrored ? 1.0 - UV.x : UV.x, UV.y);
	vec2 at = sheet_region.xy + t * sheet_region.zw;
	vec4 source = body(at);
	vec2 step_px = max(vec2(length(dFdx(at)),length(dFdy(at))) * 1.2, 1.0 / vec2(textureSize(source_sheet,0)));
	vec4 east = body(at + vec2(step_px.x,0.0));
	vec4 west = body(at - vec2(step_px.x,0.0));
	vec4 south = body(at + vec2(0.0,step_px.y));
	vec4 north = body(at - vec2(0.0,step_px.y));
	float silhouette = smoothstep(0.13,0.76,source.a - min(min(east.a,west.a),min(north.a,south.a)));
	float drawing = smoothstep(0.10,0.45,abs(intensity(east.rgb)-intensity(west.rgb)) + abs(intensity(north.rgb)-intensity(south.rgb)));
	float pigment = intensity(source.rgb);
	vec2 cell = vec2((t.x + t.y * 0.33) * 13.0,(t.y - t.x * 0.30) * 19.0);
	vec2 boundary = abs(fract(cell + 0.5) - 0.5);
	vec2 aa = max(fwidth(cell),vec2(0.002));
	vec2 strut = 1.0 - smoothstep(aa * 0.22,aa * 1.05,boundary);
	float topology = max(strut.x,strut.y) * smoothstep(0.26,0.71,pigment);
	vec3 fill = mix(vec3(0.022,0.084,0.14),vec3(0.093,0.36,0.46),pow(pigment,0.9));
	ALBEDO = fill + vec3(0.13,0.46,0.56) * drawing * 0.46
		+ vec3(0.28,0.83,0.96) * silhouette + vec3(0.045,0.16,0.21) * topology;
	ALPHA = source.a;
	ALPHA_SCISSOR_THRESHOLD = 0.085;
}
