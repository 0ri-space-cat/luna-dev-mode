shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
uniform vec3 extent=vec3(1.);
uniform float age=0.;
uniform int kind=0;
uniform vec3 daylight_ambient=vec3(1.);
varying vec3 stone;
varying vec3 face;
varying vec3 ink;
void vertex(){
	stone=VERTEX/extent;
	face=NORMAL;
	ink=COLOR.rgb;
}
void fragment(){
	vec3 p=stone;
	vec3 n=normalize(face);
	float h=p.y+(kind==0?.46:0.);
	float light=dot(n,normalize(vec3(-.72,.70,.41)));
	// A plum occlusion band, sienna cut and broad sunlit shoulder.
	vec3 violet=vec3(.39,.15,.30);
	vec3 red=vec3(.72,.255,.222);
	vec3 ochre=vec3(.96,.477,.18);
	vec3 sun=vec3(1.,.75,.28);
	vec3 cream=vec3(1.,.91,.56);
	vec3 c=mix(red,ochre,smoothstep(-.56,-.11,light));
	c=mix(c,sun,smoothstep(.15,.55,light));
	c=mix(c,cream,smoothstep(.64,.83,light));
	c=mix(c,ink,.18);
	float side=abs(n.x)>.72?p.z:p.x;
	float joint=abs(fract(.59+side*1.35+.19*p.z)-.5);
	float slant=h+.23*side-.38*joint+.10*p.z;
	float chip=smoothstep(.03,.055,slant+.31*joint);
	float foot=1.-smoothstep(.19,.217,slant);
	c=mix(c,mix(violet,red,.42+.43*chip),foot*.79);
	c=mix(c,vec3(.70,.217,.168),.29*(1.-smoothstep(.34,.36,slant)));
	c=mix(c,sun,.18*smoothstep(.72,.78,h));
	// A single broken gold vein follows the bevels, pulsing upwards at birth.
	float ridge=.49+.47*joint-.16*side+.07*n.z;
	float vein=abs(h-ridge);
	float seam=(1.-smoothstep(.008,.025,vein))*(1.-smoothstep(.37,.45,joint));
	float flash=1.-smoothstep(.025,.19,abs(slant-age*2.7+.13));
	float split=1.-smoothstep(.001,.019,abs(joint-.31-.126*h));
	split*=smoothstep(.34,.78,h)*(1.-smoothstep(.83,1.,h));
	c=mix(c,vec3(1.,.935,.56),max(split*.38,max(.91*seam,flash*.58)));
	float bevel=1.-smoothstep(.04,.115,abs(normalize(NORMAL).z));
	ALBEDO=mix(c,vec3(.32,.107,.243),.68*bevel)*mix(vec3(1.),daylight_ambient,.72);
}
