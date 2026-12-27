shader_type canvas_item;
// Local white-TV-noise tear. Exact shape is the authored polygon.
uniform float tick = 0.0;
varying vec2 local_pos;
void vertex(){local_pos=VERTEX;}
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void fragment(){
	vec2 cell=floor(local_pos*1.6);
	float n=hash(cell+vec2(floor(tick*19.0),floor(tick*17.0)*2.));
	float grain=step(.49,n);
	COLOR=vec4(vec3(grain),1.0)*COLOR;
}
