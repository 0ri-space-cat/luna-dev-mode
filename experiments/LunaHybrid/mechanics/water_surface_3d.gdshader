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
		float rush=sin(s*16.-t*6.4+.62*cos(a*3.));
		VERTEX.xy*=.69+.38*s+.16*rush+.08*sin(s*32.-t*9.+a*2.)+.40*smoothstep(.74,.97,s);
		VERTEX.xy+=u*vec2(.31*sin(9.*s-2.7*t),.44*cos(8.*s-2.*t));
	}
}
void fragment(){
	vec3 n=normalize(NORMAL);
	float f=abs(n.z);
	float coverage=smoothstep(.0,max(.001,.75*fwidth(n.z)),f);
	float rim=1.-luna_toon_edge(.28,.50,f);
	float edge=1.-luna_toon_edge(.055,.175,f);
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
		float crest=luna_toon_edge(.62,.85,cos(path))*luna_toon_edge(-.47,.38,sin(flow+.65*cos(a)));
		float curl=luna_toon_edge(.9,.985,cos(path-1.6))*luna_toon_edge(-.12,.24,sin(flow*1.61+a*2.));
		float foam=luna_toon_edge(.83,.88,s+.041*sin(a*5.+t*3.)+.033*cos(a*3.-t*1.7));
		light=max(max(crest,curl*.87),foam*.94);
		col=mix(col,vec3(.32,.33,.79),.24*(1.-luna_toon_edge(-.70,-.31,n.y)));
	} else {
		light=luna_toon_edge(.85,.9,shine);
	}
	col=mix(col,vec3(.70,1.,1.),rim);
	col=mix(col,vec3(.15,.33,.72),edge*.85);
	ALBEDO=mix(col,vec3(.95,1.,1.),light);
	ALPHA=clamp(density+.31*rim+.42*light,.0,1.)*presence*coverage;
}
