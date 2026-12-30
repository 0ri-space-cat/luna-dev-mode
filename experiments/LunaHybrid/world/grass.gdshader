shader_type spatial;
render_mode unshaded,cull_back,shadows_disabled,fog_disabled;
varying vec3 world_position;
uniform sampler2D turf_swatch : source_color, repeat_enable, filter_linear_mipmap;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){
	vec2 i=floor(p),f=fract(p);vec2 u=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),u.x),u.y);
}
void vertex(){world_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 p=world_position.xz;
	// Texture is cropped from the existing game's grass pigment only.
	// World coordinates remain fixed as the camera moves. Blending two
	// different offsets avoids a visible repeated mirror on larger maps.
	vec2 uv=p/vec2(5.4,9.0)+vec2(noise(p*.57),noise(p*.57+34.))*.045;
	vec3 a=texture(turf_swatch,uv).rgb;
	vec3 b=texture(turf_swatch,uv*vec2(1.37,1.18)+vec2(.31,.41)).rgb;
	float blend=.14+noise(p*.48)*.20;
	vec3 col=mix(a,b,blend);
	ALBEDO=col;
}
