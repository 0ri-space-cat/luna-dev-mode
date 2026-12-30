shader_type spatial;
render_mode unshaded,cull_back,shadows_disabled,fog_disabled;
uniform sampler2D rock_swatch : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 wp;
varying vec3 wn;
varying vec3 pigment;
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=MODEL_NORMAL_MATRIX*NORMAL;
	pigment=COLOR.rgb;
}
void fragment(){
	vec3 n=normalize(wn);
	// The actual local face carries the source rock material in world
	// space. Its fractures go vertically around corners and do not
	// move when the camera or character walks uphill.
	vec2 uvx=vec2(wp.z/2.5,-wp.y/1.65);
	vec2 uvz=vec2(wp.x/2.5,-wp.y/1.65);
	float w=abs(n.x)/(abs(n.x)+abs(n.z)+.0001);
	vec3 tex=mix(texture(rock_swatch,uvz).rgb,texture(rock_swatch,uvx).rgb,w);
	float lit=.83+.17*smoothstep(-.4,.6,dot(n,normalize(vec3(-.5,.4,.7))));
	ALBEDO=mix(tex,tex*mix(vec3(.82),vec3(1.13),pigment),.23)*lit;
}
