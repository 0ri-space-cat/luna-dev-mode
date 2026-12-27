shader_type canvas_item;
render_mode unshaded;
// Authored tear: bright neutral retro pixels, sampled independently per cel.
// The source is luminous, not a painted object tinted by the day/night grade.
uniform float tick = 0.0;
varying vec2 local_pos;
void vertex(){local_pos=VERTEX;}
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void fragment(){
	float cel=floor(tick*15.0);
	vec2 frame=vec2(hash(vec2(cel,173.1)),hash(vec2(cel,41.7)))*1733.0;
	vec2 cell=floor(local_pos/2.5);
	// Discrete shades, no dim intermediate haze or shifting cyan fill.
	float grain=.73+floor(hash(cell+frame)*6.0)*.054;
	COLOR=vec4(vec3(grain),1.0);
}
