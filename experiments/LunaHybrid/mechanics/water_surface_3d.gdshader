shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://rendering/toon_edge_3d.gdshaderinc"
uniform float water_time=0.;
uniform float presence=1.;
uniform float density=.2;
uniform bool current=false;
varying vec3 local_p;
void vertex(){
	local_p=VERTEX;
	if(current){
		float s=VERTEX.z;
		float t=water_time;
		float a=atan(VERTEX.y,VERTEX.x);
		// Momentum dominated jet: the axis does not wag. Small turbulent
		// surface bulges travel downstream on independently phased sides.
		float flow=s*48.-t*9.;
		float swell=.11*sin(flow+a*3.)+.073*sin(s*78.-t*13.+a*5.)+.047*cos(s*35.-t*8.-a*4.);
		VERTEX.xy*=.90+.28*s+swell*smoothstep(.02,.16,s);
	}
}
void fragment(){
	vec3 n=normalize(NORMAL);
	float f=abs(n.z);
	float coverage=smoothstep(.0,max(.001,1.15*fwidth(n.z)),f);
	float rim=1.-luna_toon_edge(.25,.46,f);
	float edge=1.-luna_toon_edge(.07,.19,f);
	float shine=dot(n,normalize(vec3(-.44,.63,.54)));
	vec3 col=mix(vec3(.13,.41,.83),vec3(.10,.784,.97),luna_toon_edge(-.54,-.48,n.y));
	col=mix(col,vec3(.36,.938,1.),luna_toon_edge(.27,.40,n.y));
	float light=0.;
	if(current){
		float a=atan(local_p.y,local_p.x);
		float s=local_p.z;
		float t=water_time;
		// Advection: independent long foam dashes and flecks race along
		// the axis. The side bands break into local facets instead of a
		// single continuous satin highlight or a spiralling ribbon.
		float flow=s*55.-t*12.;
		float lanes=cos(a*5.+.65*sin(s*12.-t*3.));
		float ribbons=luna_toon_edge(.22,.62,lanes);
		float lobe=luna_toon_edge(-.22,.60,sin(flow+1.6*cos(a*3.)));
		float fleck=luna_toon_edge(.28,.72,cos(s*84.-t*18.+a*7.));
		float torn=luna_toon_edge(.58,.88,cos(a*9.+sin(s*42.-t*7.)));
		float foam=max(ribbons*lobe,.73*fleck*torn);
		float cap=luna_toon_edge(.71,.95,s+.036*sin(a*4.+t*7.));
		light=max(.88*foam,cap*.74*luna_toon_edge(-.25,.48,sin(flow*1.35-a*4.)));
		float eddy=luna_toon_edge(-.15,.42,sin(s*37.-t*9.+a*4.)+.32*cos(a*6.));
		col=mix(vec3(.08,.53,.88),vec3(.17,.86,.98),.40+.40*eddy);
		col=mix(col,vec3(.085,.36,.78),(1.-luna_toon_edge(-.76,-.28,n.y))*.30);
	} else {
		light=luna_toon_edge(.85,.9,shine);
	}
	col=mix(col,vec3(.74,1.,1.),rim*.88);
	col=mix(col,vec3(.15,.37,.70),edge*.58);
	ALBEDO=mix(col,vec3(.95,1.,1.),light);
	float breakup=1.;
	if(current){
		float s=local_p.z;
		float t=water_time;
		float a=atan(local_p.y,local_p.x);
		float tip=.84+.055*sin(a*5.+t*5.)+.037*cos(a*3.-t*4.);
		breakup=1.-luna_toon_edge(tip,.995,s);
	}
	ALPHA=clamp(density+.25*rim+.42*light,.0,1.)*presence*coverage*breakup;
}
