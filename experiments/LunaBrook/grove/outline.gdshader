shader_type spatial;
render_mode unshaded,cull_front,fog_disabled;
uniform float wind = 0.;
void vertex(){
	vec3 p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	VERTEX.x+=UV.y*(.018*sin(2.4*wind+p.z*2.+p.x*1.6)+.012*sin(3.2*wind+p.z*.75));
	vec4 v=MODELVIEW_MATRIX*vec4(VERTEX,1.);
	vec3 n=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
	float ppm=.5*VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]);
	v.xy+=n.xy*UV.x*clamp(.015*ppm,.92,2.1)/ppm;
	v.z-=.007;
	POSITION=PROJECTION_MATRIX*v;
}
void fragment(){if(UV.x<.025){discard;} ALBEDO=vec3(.068,.15,.275);}
