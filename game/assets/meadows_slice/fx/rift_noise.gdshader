shader_type canvas_item;
// Stable authored silhouette, integer retro pixels and independently sampled
// temporal frames. No diagonal scrolling texture or procedural blur.
uniform float tick = 0.0;
uniform float glitch_gain=0.0;
varying vec2 local_pos;
void vertex(){local_pos=VERTEX;}
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void fragment(){
	float cel=floor(tick*15.0);
	vec2 frame=vec2(hash(vec2(cel,173.1)),hash(vec2(cel,41.7)))*1733.0;
	vec2 cell=floor(local_pos/2.5);
	float fine=hash(cell+frame);
	float coarse=hash(floor(cell/2.0)+frame*0.81);
	float grain=clamp(.65+floor(fine*5.0)*.071+(coarse-.5)*.11,.48,.97);
	vec3 silver=vec3(grain);
	vec3 digital=vec3(.30+grain*.66,.55+grain*.43,.78+grain*.22);
	COLOR=vec4(mix(silver,digital,glitch_gain),1.0)*COLOR;
}
