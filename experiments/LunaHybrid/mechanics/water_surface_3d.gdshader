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
		float u=sin(3.141593*s);
		float rush=sin(s*17.-t*6.4+.62*cos(a*3.));
		// A smooth core with travelling waves, not an inflated spoon at
		// the tip. Fade the side-to-side swing to nothing at the nozzle.
		float wave=.125*rush+.075*sin(s*31.-t*9.+a*2.);
		VERTEX.xy*=.77+.29*s+wave+.11*smoothstep(.65,.92,s);
		VERTEX.xy+=u*vec2(.22*sin(10.*s-2.9*t),.30*cos(9.*s-2.2*t));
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
		// Elongated glints break and rejoin in the direction of travel.
		float flow=s*14.8-t*5.8;
		float path=a*3.+1.47*sin(s*7.-t*2.83)+s*4.;
		float crest=luna_toon_edge(.69,.88,cos(path))*luna_toon_edge(-.30,.52,sin(flow+.65*cos(a)));
		float curl=luna_toon_edge(.86,.975,cos(path-1.6))*luna_toon_edge(-.18,.44,sin(flow*1.61+a*2.));
		// Foam curls travel down the stream and open into little broken
		// white lobes rather than the previous solid white bulb.
		float cap=luna_toon_edge(.86,.97,s+.025*sin(a*4.+t*3.));
		float foam=cap*(.19+.65*luna_toon_edge(-.13,.53,sin(a*4.4-t*3.4+s*23.)));
		light=max(max(crest*.93,curl*.79),foam);
		col=mix(col,vec3(.32,.33,.79),.24*(1.-luna_toon_edge(-.70,-.31,n.y)));
	} else {
		light=luna_toon_edge(.85,.9,shine);
	}
	col=mix(col,vec3(.74,1.,1.),rim*.88);
	col=mix(col,vec3(.15,.37,.70),edge*.58);
	ALBEDO=mix(col,vec3(.95,1.,1.),light);
	ALPHA=clamp(density+.31*rim+.42*light,.0,1.)*presence*coverage;
}
