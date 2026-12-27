shader_type canvas_item;
// Local white-TV-noise tear. Exact shape is the authored polygon.
uniform float tick = 0.0;
varying vec2 local_pos;
void vertex(){local_pos=VERTEX;}
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void fragment(){
	vec2 frame=vec2(floor(tick*19.0),floor(tick*17.0)*2.0);
	vec2 cell=floor(local_pos*1.12);
	float fine=hash(cell+frame);
	float coarse=hash(floor(local_pos*.57)+frame*.37);
	float speckle=pow(1.0-coarse,5.0)*.065;
	// Pale gray television snow: individual pixels remain readable, but
	// no large black areas or dark portal background.
	float grain=clamp(.72+fine*.25+(coarse-.5)*.045-speckle,.63,.985);
	COLOR=vec4(vec3(grain),1.0)*COLOR;
}
