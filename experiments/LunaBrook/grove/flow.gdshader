shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float flow_time=0.;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX.z+=.016*sin(UV.y*5.8-flow_time*4.8+UV.x*32.)*smoothstep(6.45,7.,UV.y);
}
void fragment(){
	float t=flow_time;
	float h=UV.y;
	float curtain=smoothstep(6.38,7.,h);
	float s=UV.x+.005*sin(4.3*h+UV.x*32.-t*3.);
	float lane=sin(s*22.+.67*cos(s*26.));
	float moving=h*4.2-t*5.2;
	float mist=1.-smoothstep(-.19,.57,world.y);
	vec3 c=mix(vec3(.065,.745,.856),vec3(.137,.809,.90),curtain);
	c=mix(c,vec3(.086,.608,.852),.68*smoothstep(.22,.255,lane));
	c=mix(c,vec3(.412,.896,.947),.76*mist);
	float crest=6.565+.029*sin(s*36.+t*2.)+.024*sin(s*61.-t*3.);
	float brush=.074+.085*pow(.5+.5*cos(s*69.+1.2*sin(s*33.)),3.);
	float white=1.-smoothstep(brush-.029,brush,abs(h-crest));
	float streams=0.;
	for(int j=0;j<4;j++){
		float a=float(j);
		float u=.102+.248*a+.051*sin(a*12.+.77);
		float drop=.5+.5*cos(moving+2.54*a);
		float w=.006+.009*drop;
		streams+= (1.-smoothstep(w,w+.006,abs(s-u)))*smoothstep(.07,.46,drop);
	}
	float flicks=smoothstep(.95,.99,sin(h*9.8-t*3.5+sin(s*11.)*.7))*smoothstep(.01,.571,cos(s*18.+h*3.));
	float rim=1.-smoothstep(.006,.017,min(s,1.-s));
	float paint=max(white,max(.72*rim,mix(.68*flicks,.83*streams,curtain)));
	ALBEDO=mix(c,vec3(.895,.99,.986),paint);
}
