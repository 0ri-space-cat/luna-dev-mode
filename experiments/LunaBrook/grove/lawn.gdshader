shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
varying vec3 world;
uniform vec2 feet=vec2(999.,999.);
varying vec3 tint;
void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	tint = COLOR.rgb;
}
float hash(vec2 p){
	vec3 p3=fract(p.xyx*vec3(.1031,.103,.0973));
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float cloud(vec2 p){
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void fragment(){
	vec2 p=world.xz;
	// Source grass at ba19d5c, lower midtone #a7c90f, central #b8d319,
	// light #ccdd21. Break up broad washes with short, irregular brush tips.
	vec2 q=vec2(p.x,p.y+.27*p.x+.051*sin(p.x*1.67)+.054*sin(p.y*2.7));
	float pigment=cloud(q*vec2(11.,13.)+2.7);
	float tooth=cloud(q*vec2(25.,37.)+1.9);
	q+=vec2(.068,.102)*(pigment-.5)+.047*(tooth-.5);
	float sun=cloud(q*vec2(.41,.70)+.7);
	float patch=cloud(q*vec2(1.04,2.47));
	float brush=cloud(q*vec2(3.39,7.31));
	float light=.38*sun+.32*patch+.07*brush+.03*pigment+.129;
	light+=.066*(1.-smoothstep(.0,.40,UV.x));
	float tip=.51*brush+.27*pigment+.17*tooth+.05*sun;
	float glaze=smoothstep(.33,.365,tip)-.93+smoothstep(.607,.651,tip);
	vec3 grass=mix(vec3(.597,.754,.092),vec3(.731,.826,.106),smoothstep(.27,.51,light));
	grass=mix(grass,vec3(.838,.882,.144),smoothstep(.51,.748,light));
	grass+=vec3(.049,.028,.012)*glaze;
	grass+=vec3(.016,.01,.004)*(tooth-.5);
	grass=mix(grass,vec3(.36,.651,.194),UV.y*.75);
	vec2 v=p-feet;
	float shadow=length((v-vec2(.11,.02))*vec2(1.78,2.96));
	float ao=length((v-vec2(.01,.02))*vec2(2.78,4.52));
	grass=mix(grass,vec3(.21,.36,.25),.39*(1.-smoothstep(.91,1.04,shadow))+.35*(1.-smoothstep(.28,1.,ao)));
	float tree=1.-smoothstep(1.46,2.18,length((p-vec2(-4.84,5.86))*vec2(.77,1.32))+.23*(pigment+brush));
	grass=mix(grass,vec3(.26,.465,.26),tree*(.20+.13*smoothstep(.15,.43,cloud(p*2.7))));
	ALBEDO=grass*tint;
}
