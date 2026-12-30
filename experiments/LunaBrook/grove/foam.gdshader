shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform float flow_time=0.;
varying vec3 shade;
void vertex(){
	float t = flow_time;
	VERTEX.y+=.028*sin(5.*t+UV.x);
	if(UV.y>0.){
		float f=fract(t*.89+UV.x);
		VERTEX.y+=UV.y*sin(f*3.14159);
		VERTEX.z+=.49*f;
		VERTEX.x+=.21*sin(UV.x*75.)*f;
	}
	shade=COLOR.rgb;
}
void fragment(){
	float h=normalize(NORMAL).y;
	ALBEDO=mix(vec3(.29,.809,.976),shade,smoothstep(-.48,-.26,h));
}
