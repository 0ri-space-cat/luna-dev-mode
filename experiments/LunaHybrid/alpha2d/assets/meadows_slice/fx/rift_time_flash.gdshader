shader_type canvas_item;
render_mode unshaded;
uniform float coverage : hint_range(0., 1.)=0.0;
uniform float clock=0.0;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
	vec2 p=UV-.5;
	float r=length(p*vec2(1.25,1.0));
	float cel=floor(clock*18.);
	float pixel=hash(floor(UV*vec2(72.,46.))+vec2(cel*2.7,cel*8.2));
	float ring=exp(-pow((r-.60*(1.-coverage))/.12,2.));
	vec3 cold=mix(vec3(.30,.81,.97),vec3(.78,.65,1.),smoothstep(-.35,.35,p.x));
	vec3 flash=mix(cold,vec3(.98,1.,1.),.58+.30*ring+.08*pixel);
	COLOR=vec4(flash,coverage);
}
