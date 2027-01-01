shader_type canvas_item;
render_mode unshaded;
uniform vec2 center;
uniform vec2 travel;
uniform float age;
uniform float radius;
uniform float spin;

float hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}
float stars(vec2 p, float pitch, float rate) {
	vec2 q = p/pitch;
	vec2 tile = floor(q);
	float s = hash(tile);
	vec2 at = fract(q)-(.15+.7*vec2(s,hash(tile+7.13)));
	float sparkle = .65+.35*sin(age*rate+66.0*s);
	float l = length(at);
	float beam = min(abs(at.x),abs(at.y))*8.0 + l;
	return sparkle*(smoothstep(.42,.99,s)*exp(-l*125.0)+step(.88,s)*(exp(-beam*16.0)+.29*exp(-l*14.0)));
}
void fragment() {
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	vec2 sky = (UV-.5)*aspect;
	vec2 p = sky+travel*.17;
	float mist = sin(p.x*4.+sin(p.y*6.-age*.07))+cos(p.y*6.+p.x*3.+age*.13);
	vec3 space = vec3(.022,.012,.075)+vec3(.055,.032,.12)*(.5+.25*mist);
	space += vec3(.13,.044,.18)*exp(-abs(p.y+.32*p.x+.13*sin(p.x*5.+age*.09))*8.);
	space += vec3(.65,.82,1.)*stars(p, .048,2.0);
	space += vec3(1.,.72,.97)*stars(sky+travel*.51,.125,3.);
	space *= 1.-.52*smoothstep(.36,1.08,length(sky));
	vec2 v = (UV-center)*aspect;
	v.x += v.y*.35;
	v.y *= 1.28;
	float d = length(v)/max(.0001,radius);
	float a = atan(v.y,v.x+.00001);
	float spiral = .5+.5*cos(a*3.+d*12.+spin*9.+.8*sin(5.*a+d*8.+spin*6.));
	float edge = abs(d-.64);
	vec3 light = mix(vec3(.39,.13,1.),vec3(1.,.36,.94),.5+.5*sin(a*2.+spin*3.));
	vec3 vortex = vec3(.02,.008,.055)+light*(.48+spiral)*exp(-edge*3.3);
	vortex += vec3(1.,.81,1.)*exp(-edge*32.);
	vortex *= smoothstep(.54,.65,d);
	float alpha = (1.-smoothstep(.77,1.67,d))*smoothstep(.0,.015,radius);
	// Stars are visible through the core. The same moving rim reveals the meadow on return.
	float inside = (1.-smoothstep(.50,.57,d))*smoothstep(.10,.52,radius);
	COLOR = vec4(mix(vortex,space,inside),alpha);
}
