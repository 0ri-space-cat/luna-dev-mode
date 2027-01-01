shader_type canvas_item;
// Overlay only: use source alpha at native sprite resolution. The spreading
// clusters are not a clipped half-plane and never replace the base material.
uniform float amount=0.0;
uniform float tick=0.0;
uniform float seed=1.0;
varying vec4 tint;
void vertex(){tint=COLOR;}
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void fragment(){
	vec4 base=texture(TEXTURE,UV);
	vec2 pixel=UV/TEXTURE_PIXEL_SIZE;
	vec2 tile=floor(pixel/vec2(8.,7.));
	float frame=floor(tick*11.);
	float patches=.56*hash(tile+vec2(seed,frame*.13))+.44*hash(floor(tile*.42)+vec2(seed*.31,frame*.09));
	float spread=smoothstep(.70-amount*.63,.83-amount*.63,patches);
	float noise=hash(floor(pixel/vec2(1.7,1.5))+vec2(frame*7.,seed*13.));
	float shade=.985-pow(1.0-noise,3.6)*.23;
	vec3 rgb=vec3(shade);
	COLOR=vec4(rgb*tint.rgb,base.a*spread*min(1.0,amount*1.7)*tint.a);
}
