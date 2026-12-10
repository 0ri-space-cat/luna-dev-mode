shader_type canvas_item;
render_mode unshaded;
uniform vec2 cel_y = vec2(0.0, 620.0);
uniform vec3 crown_delta = vec3(0.0);
uniform vec3 fabric_delta = vec3(0.0);
uniform vec3 trim_delta = vec3(0.0);
uniform vec3 hair_delta = vec3(0.0);
uniform vec3 shorts_delta = vec3(0.0);
uniform vec3 skin_delta = vec3(0.0);
uniform vec3 ink_delta = vec3(0.0);

float span(float t, float lo0, float lo1, float hi0, float hi1) {
	return smoothstep(lo0, lo1, t) * (1.0 - smoothstep(hi0, hi1, t));
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec3 rgb = c.rgb * 255.0;
	float y = clamp((UV.y / TEXTURE_PIXEL_SIZE.y - cel_y.x) / max(cel_y.y - cel_y.x, 1.0), 0.0, 1.0);
	float r = rgb.r, g = rgb.g, b = rgb.b;
	float violet = span(r, 46., 87., 195., 222.) * span(b-r, 7., 23., 75., 103.)
		* smoothstep(18., 44., b-g) * smoothstep(67., 121., b);
	float top = 1.0-smoothstep(.26,.39,y);
	float crown = violet*top;
	float fabric = violet*(1.0-top);
	float rose = smoothstep(152.,189.,r) * smoothstep(4.,11.,r-b) * smoothstep(9.,24.,b-g)
		* smoothstep(110.,153.,b) * (1.0-smoothstep(213.,241.,g));
	float trim = rose*(1.0-smoothstep(.235,.31,y))*(1.0-smoothstep(148.,175.,g));
	float hair = rose*smoothstep(.17,.28,y)*(1.0-smoothstep(.51,.62,y))*smoothstep(132.,168.,g);
	float shorts = rose*smoothstep(.56,.66,y)*(1.0-smoothstep(.75,.85,y));
	float skin = smoothstep(172.,221.,r)*smoothstep(6.,16.,r-g)*span(g-b,5.,14.,54.,75.)*smoothstep(117.,147.,b);
	float ink = (1.0-smoothstep(44.,79.,r))*(1.0-smoothstep(28.,48.,g))*(1.0-smoothstep(64.,96.,b))*smoothstep(-2.,8.,b-r);
	float protect_edge = smoothstep(.37,.80,c.a);
	vec3 delta = crown*crown_delta+fabric*fabric_delta+trim*trim_delta+hair*hair_delta+shorts*shorts_delta+skin*skin_delta+ink*ink_delta;
	c.rgb = clamp((rgb + delta*protect_edge/max(1.0,(crown+fabric+trim+hair+shorts+skin+ink)*protect_edge))/255.0, 0.0, 1.0);
	COLOR = c;
}
