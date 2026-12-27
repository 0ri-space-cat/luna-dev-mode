shader_type canvas_item;
// Local white-TV-noise tear. Exact shape is the authored polygon.
uniform float tick = 0.0;
varying vec2 local_pos;
void vertex(){local_pos=VERTEX;}
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void fragment(){
	vec2 frame=vec2(floor(tick*19.0),floor(tick*17.0)*2.0);
	vec2 cell=floor(local_pos*1.7);
	float fine=hash(cell+frame);
	float coarse=hash(floor(local_pos*.76)+frame*.37);
	float speckle=pow(1.0-fine,3.8)*.16+pow(1.0-coarse,6.0)*.13;
	float grain=clamp(.985-speckle+fine*.022,.72,1.0);
	COLOR=vec4(vec3(grain),1.0)*COLOR;
}
