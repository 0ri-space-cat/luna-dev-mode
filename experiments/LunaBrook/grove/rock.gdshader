shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
varying vec3 tint;
varying float hint_seed;
void vertex(){tint=COLOR.rgb;hint_seed=COLOR.a;}
void fragment(){
	// UV.x follows a single stone face. UV.y is height down the bank.
	float x=UV.x;
	float h=UV.y;
	float key=hint_seed;
	float split=.37+.76*key;
	float jag=.044*sin(6.7*h+key*8.)+.027*sin(16.*h+key*10.);
	float crack=x-.43-key*.29-jag;
	float fissure=(1.-smoothstep(.006,.036,abs(crack)))*(1.-smoothstep(.09,.56,abs(h-split)));
	float edge=1.-smoothstep(.0,.049,x);
	float plane=smoothstep(split-.03,split+.02,h-.19*x-.3*jag);
	vec3 c=tint*mix(1.035,.887,plane);
	c+=vec3(.041,.028,.032)*(1.-smoothstep(.17,.21,x));
	c=mix(c,vec3(.249,.082,.364),.54*max(fissure*smoothstep(.35,.76,key),edge));
	ALBEDO=c;
}
