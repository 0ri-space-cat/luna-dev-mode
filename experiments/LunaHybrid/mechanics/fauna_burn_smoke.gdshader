shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;
uniform float morph=0.;
uniform float opacity=1.;
varying vec3 local_n;
void vertex(){
	// Small organic rolling lobes on a real rounded volume, no sprite.
	vec3 p=normalize(VERTEX);
	float bump=1.+.11*sin(p.x*7.+p.y*4.+morph)*sin(p.z*6.-morph*.7)+.055*cos(p.y*9.+p.z*5.+morph);
	VERTEX*=bump;
	local_n=NORMAL;
}
void fragment(){
	float face=abs(dot(normalize(NORMAL),normalize(VIEW)));
	float tone=smoothstep(-.4,.65,dot(normalize(NORMAL),normalize(vec3(-.25,.84,.38))));
	ALBEDO=mix(vec3(.23,.18,.23),vec3(.44,.35,.37),tone*.65);
	ALPHA=opacity*smoothstep(.03,.75,face);
}
