shader_type canvas_item;
render_mode unshaded;
float hash(vec2 p) {
	return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);
}
void fragment() {
	vec2 cell=floor(FRAGCOORD.xy*.8);
	float grain=hash(cell+floor(TIME*24.)*vec2(2.31,7.13));
	float line=.017*sin(FRAGCOORD.y*.38+floor(TIME*12.)*.2);
	vec3 rgb=vec3(.91,.91,.94)+vec3((grain-.5)*.14+line);
	COLOR=vec4(rgb,1.)*COLOR;
}
