shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform float flow_time=0.;
void vertex(){
	float t = flow_time;
	if(UV.x>1.){
		float f=fract(t*.89+UV.x);
		VERTEX.y+=UV.y*sin(f*3.14159);
		VERTEX.z+=.49*f;
		VERTEX.x+=.21*sin(UV.x*75.)*f;
	}else{
		VERTEX.y+=.039*sin(3.6*t+28.*UV.x)*sin(UV.y*3.14159);
		VERTEX.z+=.046*sin(2.*t+20.*UV.x)*UV.y;
	}
}
void fragment(){
	float edge=UV.y+.051*sin(UV.x*24.+flow_time*2.)+.055*cos(UV.x*51.);
	vec3 c=mix(vec3(.94,1.,1.),vec3(.674,.955,1.),smoothstep(.63,.675,edge));
	c=mix(c,vec3(.23,.817,.94),smoothstep(.84,.868,edge));
	ALBEDO=UV.x>1.?vec3(.947,.99,1.):c;
}
