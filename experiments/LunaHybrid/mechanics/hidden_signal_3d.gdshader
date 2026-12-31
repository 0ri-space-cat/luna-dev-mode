shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// Local coordinates on the front of the pulse. No screen texture or post pass.
uniform float clock=0.0;
uniform float life=0.0;
uniform bool pulse=false;
varying vec2 signal_uv;
const vec3 ROSE=vec3(1.,.165,.638);
const vec3 SKY=vec3(.09,.856,1.);
const vec3 INK=vec3(.18,.066,.31);
const vec3 PEARL=vec3(1.,.975,.95);
void vertex(){
	signal_uv=VERTEX.xy;
}
float signal_star(vec2 p,float r){
	p=abs(p);
	float d=p.x+p.y+3.85*p.x*p.y;
	float aa=clamp(fwidth(d)*.50,.005,.06);
	return 1.-smoothstep(r-aa,r+aa,d);
}
float noise_line(float i){
	return fract(sin(i*42.53+6.78)*1031.52);
}
void fragment(){
	vec2 p=signal_uv;
	float tick=floor(clock*17.);
	float row=floor(p.y*11.+.37);
	float jitter=noise_line(row+tick*3.);
	float cut=step(.73,jitter);
	float glitch=.58+.42*sin(clock*34.+row*.72);
	float jump=(.082+.065*glitch)*cut*sign(noise_line(7.*row-tick)-.5);
	float spread=.084+.048*cos(clock*37.)+.043*cut;
	float open=pulse?smoothstep(.04,.40,life):.0;
	float close=pulse?smoothstep(.58,.88,life):.0;
	float amp=pulse?1.-smoothstep(.76,1.,life):1.;
	// Horizontal tearing is stepped. The two colour contours drift continuously
	// in opposite directions between tears, then collapse into a scan line.
	vec2 q=vec2(p.x+jump,p.y/max(.055,1.-close));
	float r=pulse?.47+.196*open:.565+.027*cos(clock*24.);
	vec2 split=vec2(spread*(1.+.40*open)*cos(clock*20.),.055*sin(clock*20.));
	float left=signal_star(q+split,r);
	float right=signal_star(q-split,r);
	float edge=signal_star(q,r+.026);
	float inside=signal_star(q,r-.060);
	float hole=signal_star(q,max(.0,r-.36+.245*open))*open;
	float hot=signal_star(q,r-.23);
	float opacity=max(max(left,right),edge);
	vec3 rgb=mix(ROSE,SKY,right);
	rgb=mix(rgb,INK,edge);
	rgb=mix(rgb,mix(vec3(.79,.66,1.),PEARL,hot),inside);
	rgb=mix(rgb,PEARL,hot*.61);
	opacity*=1.-hole;
	// Thin displaced scan lines extend only a fraction of the body's radius.
	float bar=step(.77,noise_line(row+tick*3.+4.));
	bar*=1.-smoothstep(.011,.026,abs(fract(p.y*11.+.37)-.50)/11.);
	bar*=1.-smoothstep(.07,.20,abs(p.x-.5*sign(jump+.001)*(.53+.18*jitter)));
	bar*=1.-smoothstep(.41,.69,abs(p.y));
	bar*=1.-close;
	rgb=mix(rgb,mix(SKY,ROSE,step(.5,jitter)),bar*(1.-inside));
	opacity=max(opacity,bar);
	float scan=(1.-smoothstep(.016,.043,abs(p.y)))*(1.-smoothstep(.47,.87,abs(p.x)))*close;
	rgb=mix(rgb,PEARL,scan);
	opacity=max(opacity,scan)*amp;
	if(opacity<.012)discard;
	ALBEDO=rgb;
	ALPHA=opacity;
}
