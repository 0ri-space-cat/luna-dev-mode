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
	vec2 q=vec2(p.x,p.y+.22*p.x+.13*sin(p.x*1.9));
	float edge=1.-smoothstep(.0,.32,UV.x);
	float lane=1.-smoothstep(.28,1.52,abs(p.x+.59*p.y-1.05-.46*cos(1.05*p.y)));
	float light=.31+.32*cloud(p*1.25)+.073*sin(p.x*1.8+p.y*.67)+lane*.19;
	float dash=cloud(q*vec2(1.7,7.3)+2.);
	float pigment=cloud(q*vec2(6.,22.));
	float fleck=cloud(q*vec2(13.,47.));
	light+=.139*(dash-.5)+.084*(pigment-.5)+.046*(fleck-.5);
	light+=.056*smoothstep(.57,.61,dash*.72+pigment*.28)+.115*edge;
	vec3 grass=mix(vec3(.491,.733,.326),vec3(.85,.902,.359),smoothstep(.05,.96,light));
	grass=mix(grass,vec3(.974,.97,.562),.26*smoothstep(.765,.79,dash*.75+pigment*.25));
	grass=mix(grass,vec3(.31,.645,.425),UV.y);
	vec2 v=p-feet;
	float shadow=length((v-vec2(.14,.02))*vec2(1.73,2.83));
	float ao=length((v-vec2(.01,.02))*vec2(2.78,4.52));
	grass=mix(grass,vec3(.17,.37,.31),.44*(1.-smoothstep(.85,1.06,shadow))+.34*(1.-smoothstep(.28,1.,ao)));
	float tree=1.-smoothstep(1.46,2.18,length((p-vec2(-4.84,5.86))*vec2(.77,1.32))+.23*(pigment+dash));
	grass=mix(grass,vec3(.21,.41,.38),tree*(.21+.15*smoothstep(.15,.43,cloud(p*2.7))));
	ALBEDO=grass*tint;
}
