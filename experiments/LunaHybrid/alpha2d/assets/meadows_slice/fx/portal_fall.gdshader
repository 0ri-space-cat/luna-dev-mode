shader_type canvas_item;
render_mode unshaded;
uniform float elapsed = 0.0;

float hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}

float stars(vec2 p,float pitch,float seed) {
	vec2 cell=floor(p/pitch);
	float h=hash(cell+seed);
	vec2 at=fract(p/pitch)-(.16+.68*vec2(h,hash(cell+seed+8.13)));
	float core=exp(-length(at*vec2(1.0,.62))*92.0);
	float streak=exp(-abs(at.x)*107.0-abs(at.y)*14.0);
	return (core+streak*.24)*smoothstep(.59,.98,h)*(.73+.27*sin(elapsed*1.7+h*21.0));
}

void fragment() {
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 p=(UV-vec2(.5,.46))*aspect;
	float r=length(p*vec2(.86,1.0));
	float sweep=atan(p.y,p.x+.00001);
	float rings=log(max(.045,r))*11.0+elapsed*2.1;
	float lamps=pow(.5+.5*cos(rings+sin(sweep)*.40),11.0);
	float tunnel=smoothstep(.04,.67,r)*(1.0-smoothstep(.77,1.36,r));
	vec3 base=vec3(.023,.018,.075);
	base+=vec3(.072,.048,.154)*tunnel;
	base+=vec3(.15,.16,.34)*lamps*tunnel*.45;
	float dawn=smoothstep(1.15,5.0,elapsed);
	vec2 drift=vec2(0.0,elapsed*.113);
	base+=vec3(.62,.77,1.0)*stars(p+drift,.121,3.8)*dawn;
	base+=vec3(.44,.55,.95)*stars(p+drift*.51,.071,6.8)*dawn*.56;
	base*=1.0-.52*smoothstep(.52,1.18,r);
	COLOR=vec4(base,smoothstep(0.0,.82,elapsed));
}
