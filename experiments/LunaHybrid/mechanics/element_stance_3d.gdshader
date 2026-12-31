shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 element_color : source_color = vec4(1.,.6,.4,1.);
uniform float flow_phase=0.;
uniform float charge_strength=0.;
float sparkle(vec2 p){
	p=abs(p);
	float d=sqrt(p.x*.98)+sqrt(p.y*.59);
	return 1.-smoothstep(.84,1.08,d);
}
void fragment(){
	float y=1.-UV.y;
	float t=flow_phase*6.283185;
	float x=UV.x-.5-.019*sin(8.*y-t);
	float height=smoothstep(.005,.15,y)*(1.-smoothstep(.62,.98,y));
	float w=.30+.079*sin(y*3.);
	float mist=height*(1.-smoothstep(.03,.485,abs(x)));
	float weight=mist*(.49+.08*sin(y*8.-t));
	float fleck=0.;
	float wisp=0.;
	for(int i=0;i<2;i++){
		float s=i==0?-1.:1.;
		float path=s*x-w*.81+.070*cos(y*6.-t*.5+s);
		float life=smoothstep(.04,.44,.5+.5*sin(y*7.-t+s*1.8));
		wisp+=height*(1.-smoothstep(.0,.017+.03*life,abs(path)))*life;
	}
	for(int j=0;j<7;j++){
		float id=float(j);
		float u=fract(flow_phase+id*.372);
		float side=(j%2==0)?1.:-1.;
		float step_x=side*(.21+.092*sin(id*3.48+u*5.));
		float size=(.015+.019*fract(id*.62))*(.21+.79*sin(u*3.14159));
		fleck+=sparkle(vec2(x-step_x,(y-u*.9-.045)*1.44)/size)*sin(u*3.14159);
	}
	vec3 accent=mix(element_color.rgb,vec3(1.,.89,.94),.19);
	vec3 body=mix(element_color.rgb*.86,accent,smoothstep(.08,.78,y));
	ALBEDO=mix(body,vec3(1.,.982,.81),min(1.,fleck*1.57+wisp*.57));
	ALPHA=min(.97,weight+fleck+.33*wisp)*charge_strength;
}
