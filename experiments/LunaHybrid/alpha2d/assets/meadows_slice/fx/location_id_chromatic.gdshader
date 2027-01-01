shader_type canvas_item;
render_mode unshaded;
// Authored ID treatment: calm hybrid 03+02. One unchanged opaque text core,
// chromatic rings and staggered horizontal echoes. No random glyphs.
uniform sampler2D sprite_tex : filter_linear, repeat_disable;
uniform float cel = 0.0;
uniform float ui_scale = 1.0;
varying vec4 tint;

void vertex() { tint = COLOR; }

float glyph(vec2 uv) {
	if (min(uv.x, uv.y) < 0.0 || max(uv.x, uv.y) > 1.0) { return 0.0; }
	return texture(sprite_tex, uv).a;
}

float expanded(vec2 p, vec2 d) {
	float a = glyph(p);
	a = max(a, glyph(p + vec2(d.x, 0.0)));
	a = max(a, glyph(p - vec2(d.x, 0.0)));
	a = max(a, glyph(p + vec2(0.0, d.y)));
	a = max(a, glyph(p - vec2(0.0, d.y)));
	a = max(a, glyph(p + d));
	a = max(a, glyph(p - d));
	a = max(a, glyph(p + vec2(d.x, -d.y)));
	return max(a, glyph(p + vec2(-d.x, d.y)));
}

float ring(vec2 p, vec2 d) {
	return max(0.0, expanded(p, d) - glyph(p));
}

// Straight-alpha over. Preserve the bright core on top of all echo layers.
vec4 ink_over(vec4 dst, vec3 ink, float alpha) {
	float a = alpha + dst.a * (1.0 - alpha);
	return vec4((ink * alpha + dst.rgb * dst.a * (1.0-alpha)) / max(a, 0.00001), a);
}

void fragment() {
	vec2 pixel = TEXTURE_PIXEL_SIZE;
	float k = max(0.45, ui_scale);
	float base = max(1.0, floor(k + 0.5));
	float step_frame = mod(cel, 8.0);
	float beat = mod(step_frame, 4.0);
	float pulse = (beat == 1.0 || beat == 2.0) ? 1.0 : 0.52;
	float shift = floor((2.3 + 1.25 * pulse) * k + 0.5);
	float vertical = max(1.0, floor((1.0 + 0.45 * pulse) * k + 0.5));
	vec2 blue_pos = UV - vec2(-shift, vertical) * pixel;
	vec2 pink_pos = UV - vec2(shift, -vertical) * pixel;
	vec3 cyan = vec3(74.0,242.0,235.0)/255.0;
	vec3 pink = vec3(242.0,88.0,189.0)/255.0;
	vec3 white = vec3(249.0,251.0,255.0)/255.0;
	vec4 result = vec4(vec3(21.0,19.0,40.0)/255.0, expanded(UV,pixel * max(base, floor(1.7*k+0.5))) * 0.88);
	result = ink_over(result, cyan, ring(blue_pos,pixel*base)*0.96);
	result = ink_over(result, pink, ring(pink_pos,pixel*base)*0.94);
	float band = max(2.0,floor(3.0*k+0.5));
	float sign_y = mod(floor(UV.y / pixel.y / band) + step_frame,2.0) > 0.5 ? 1.0 : -1.0;
	float hard_step = floor((1.7+1.8*pulse*float(mod(floor(UV.y/pixel.y/band)+step_frame,3.0)==0.0))*k+0.5);
	vec2 band_pos = UV - vec2(sign_y*hard_step,-sign_y*vertical)*pixel;
	result = ink_over(result, sign_y>0.0?cyan:pink, glyph(band_pos)*0.81);
	result = ink_over(result, cyan, glyph(UV-vec2(-base,base)*pixel)*0.60);
	result = ink_over(result, pink, glyph(UV-vec2(base,-base)*pixel)*0.60);
	result = ink_over(result, white, glyph(UV));
	COLOR=vec4(result.rgb*tint.rgb,result.a*tint.a);
}
