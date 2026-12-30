shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float flow_time=0.;
uniform vec2 source=vec2(-3.02,-4.20);
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float d=smoothstep(.04,.65,UV.x);
	float t=flow_time;
	VERTEX.y+=d*(.008*sin(6.6*world.z+t*2.)+.006*cos(4.7*world.x+world.z*3.1-t*1.6));
}
float streak(vec2 p,float t){
	float v=sin(p.y+sin(1.37*p.x+t)+.24*sin(5.1*p.x-t)+t)*.5+.5;
	return smoothstep(.933,.999,v)*smoothstep(.15,.83,cos(p.x*2.+t+.33*sin(p.y)));
}
void fragment(){
	vec2 p=world.xz;
	float t=flow_time;
	vec2 r=p-source;
	float ripple=sin(9.7*p.x+6.8*p.y+t*.94)+.65*cos(3.9*p.x-7.*p.y+t*1.7);
	float bank=UV.x+.039*ripple;
	float deep=smoothstep(.16,1.67,bank+.13*sin(3.*p.x+2.3*p.y));
	float reflection=1.-smoothstep(.21,1.42,r.y+.22*ripple);
	vec3 col=mix(vec3(.286,.943,.903),vec3(.039,.682,.921),deep);
	col=mix(col,vec3(.147,.401,.782),.78*reflection+.2*deep);
	col+=vec3(.021,.027,.02)*smoothstep(.02,.14,ripple);
	col+=vec3(.015,.03,.021)*smoothstep(.76,.87,sin(22.*p.y+2.*ripple+t*.63));
	vec2 cell=p*vec2(1.9,1.34);
	vec2 delta=abs(fract(cell)-.5);
	float spark=pow(max(0.,cos(18.9*floor(cell.x)+73.27*floor(cell.y)+t*2.78)),24.);
	spark*=1.-smoothstep(.007,.018,delta.x*delta.y*5.+.113*max(delta.x,delta.y));
	float wakes=streak(p*vec2(1.44,11.),t*.73)+.32*streak(p*vec2(2.1,22.)+.65,-t*.58);
	float shore=1.-smoothstep(.095,.154,bank);
	float ring=length(vec2(r.x*.80,r.y))+.038*ripple;
	float crest=smoothstep(.91,.995,sin(15.*ring-t*3.8))*smoothstep(-.4,.51,sin(5.*p.x+ripple));
	crest*=1.-smoothstep(.95,1.91,ring);
	wakes+=.96*crest;
	col=mix(col,vec3(.776,1.,1.),clamp(.87*shore+.57*wakes,0.,1.));
	float white=1.-smoothstep(.47,.67,ring-.043*ripple);
	col=mix(col,vec3(.91,.998,1.),white);
	ALBEDO=mix(col,vec3(.98,1.,1.),spark);
}
