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
	float across=UV.x;
	float h=UV.y;
	float m=smoothstep(6.33,6.99,h);
	float pool=1.-smoothstep(.0,.44,world.y+.30);
	float s=across+.0048*sin(h*5.+across*40.-t*3.7);
	float cell=.5+.5*sin(s*45.+sin(15.*s)*1.3);
	float strand=.5+.5*sin(s*97.+sin(21.*s));
	float current=h*6.2-t*8.6;
	vec3 col=mix(vec3(.045,.76,.898),vec3(.095,.56,.903),m);
	col=mix(col,vec3(.06,.388,.799),smoothstep(.29,.48,abs(across-.5))*.74);
	col+=vec3(.014,.146,.081)*mix(.25,1.,m)*smoothstep(.44,.62,cell);
	col+=vec3(.05,.074,.04)*smoothstep(.73,.84,strand);
	float veins=smoothstep(.91,.989,strand)*smoothstep(.03,.53,cos(current*.67+12.*s));
	veins+=smoothstep(.80,.912,cell)*smoothstep(.36,.76,cos(current+sin(s*10.)*4.5));
	float lip=1.-smoothstep(.013,.113,abs(h-6.57+.027*sin(s*35.+t*2.7)));
	float rim=1.-smoothstep(.009,.028,min(across,1.-across));
	float glints=smoothstep(.80,.99,cos(h*10.-t*3.1+sin(s*12.+t)*.72))*(1.-m)*smoothstep(.42,.86,cos(18.*s+h*4.));
	col=mix(col,vec3(.38,1.,.992),.65*pool+.44*lip);
	col=mix(col,vec3(.89,1.,1.),clamp(veins*mix(.08,.84,m)+lip*.95+.92*rim+glints*.77,0.,1.));
	ALBEDO=col;
}
