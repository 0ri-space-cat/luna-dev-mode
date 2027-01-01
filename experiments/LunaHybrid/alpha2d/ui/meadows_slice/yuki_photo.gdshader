shader_type canvas_item;
render_mode unshaded;

uniform vec2 image_extent = vec2(1.0);
uniform vec2 display_extent = vec2(1.0);
uniform float rounded = 16.0;
uniform bool cover = false;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 box = max(display_extent,vec2(1.0));
	vec2 img = max(image_extent,vec2(1.0));
	vec2 sizing = box / img;
	float fit = cover ? max(sizing.x,sizing.y) : min(sizing.x,sizing.y);
	vec2 art = img * fit;
	vec2 clipped = min(art,box);
	vec2 point = (UV - vec2(.5)) * box;
	float radius = min(rounded,min(clipped.x,clipped.y)*.5);
	vec2 delta = abs(point) - clipped*.5 + vec2(radius);
	float edge = length(max(delta,vec2(0.0))) + min(max(delta.x,delta.y),0.0) - radius;
	float feather = max(.65,fwidth(edge));
	vec4 pixel = texture(TEXTURE,clamp(point / art + vec2(.5),vec2(0.0),vec2(1.0)));
	COLOR = vec4(pixel.rgb,pixel.a * (1.0-smoothstep(-feather,feather,edge))) * tint;
}
