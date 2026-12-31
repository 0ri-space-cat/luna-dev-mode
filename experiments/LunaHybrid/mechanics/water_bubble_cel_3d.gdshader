shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://rendering/toon_edge_3d.gdshaderinc"
uniform float water_time=0.;
uniform float presence=1.;
uniform float fill_alpha=.12;
uniform vec3 fill_tint=vec3(.55,.91,1.);
float glint(vec2 at,float size){
	vec2 q=abs(at/size);
	return 1.-luna_toon_edge(.85,1.14,sqrt(q.x)+sqrt(q.y*.69));
}
float crescent(vec2 p,float a,float radius,float length_arc,float pen){
	float d=atan(p.y,p.x)-a;
	float along=abs(atan(sin(d),cos(d)))/length_arc;
	float half_w=pen*sqrt(max(.0,1.-along*along));
	return (1.-luna_toon_edge(half_w-.008,half_w+.008,abs(length(p)-radius)))*(1.-luna_toon_edge(.94,1.03,along));
}
void fragment(){
	vec2 p=normalize(NORMAL).xy;
	float r=length(p);
	float coverage=smoothstep(.0,max(.0001,.75*fwidth(r)),1.-r);
	float t=water_time;
	float cast=step(.51,fill_alpha);
	float wave=.031*sin(p.x*7.+t*2.7)+.018*cos(p.x*12.-t*3.1);
	float level=p.y+.15*p.x+wave;
	float tide=1.-luna_toon_edge(-.63,-.603,level);
	float under=1.-luna_toon_edge(-.54,-.48,level);
	float rim=luna_toon_edge(.71,.922,r);
	float edge=luna_toon_edge(.963,.995,r);
	vec3 sky=mix(vec3(.10,.71,.99),vec3(.46,.97,.99),luna_toon_edge(-.18,.79,p.y));
	vec3 tide_ink=mix(vec3(.33,.31,.81),vec3(.09,.81,1.),luna_toon_edge(-1.,-.58,p.y));
	vec3 col=mix(sky,fill_tint,.18);
	col=mix(col,tide_ink,tide*.88);
	col=mix(col,vec3(.30,.26,.76),rim*.45);
	float alpha=fill_alpha+rim*.29+.12*under+.22*tide;
	// Thin pool at the foot of the globe with a moving meniscus.
	float line=(1.-luna_toon_edge(.009,.029,abs(level+.607)))*(1.-luna_toon_edge(.76,.985,r));
	float silver=luna_toon_edge(.873,.917,r)*(1.-luna_toon_edge(.951,.978,r));
	vec3 pearl=mix(vec3(.97,.82,1.),vec3(.69,1.,1.),.5+.5*sin(p.x*3.+t*1.6));
	col=mix(col,mix(vec3(.125,.63,1.),pearl,silver),luna_toon_edge(.81,.928,r));
	col=mix(col,vec3(.19,.28,.66),edge);
	float light=crescent(p,2.24+.043*sin(t*2.),.763,.48,.062+.03*cast);
	light+=crescent(p,-.78+.07*cos(t*1.7),.803,.36,.025);
	light+=1.-luna_toon_edge(.041,.062,length(p-vec2(-.76,.18)));
	light+=.81*line;
	float angle=.57+.18*sin(1.7*t);
	light+=glint(p-.84*vec2(cos(angle),sin(angle)),.126+.037*cos(4.3*t));
	light+=glint(p-vec2(-.51,-.61+wave),.071);
	col=mix(col,vec3(1.,1.,.975),min(1.,light));
	ALBEDO=col;
	ALPHA=presence*coverage*clamp(max(alpha,max(light,luna_toon_edge(.77,.925,r))),0.,1.);
}
