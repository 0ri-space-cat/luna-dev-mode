shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 stop_point;
uniform vec3 start_point;
uniform vec3 forward_axis=vec3(1.,0.,0.);
uniform int style=0;
uniform vec4 cloud_tint=vec4(1.);
varying vec3 world_p;
varying vec4 pigment;
void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	pigment=COLOR*cloud_tint;
}
void fragment(){
	if(dot(world_p-stop_point,forward_axis)>.006 || dot(world_p-start_point,forward_axis)<-.012)discard;
	float face=abs(dot(normalize(NORMAL),normalize(VIEW)));
	float toy=dot(normalize(NORMAL),normalize(vec3(-.37,.78,.51)));
	vec3 col=pigment.rgb*mix(.83,1.15,smoothstep(-.48,.46,toy));
	float opacity=pigment.a;
	if(style==4){
		col=pigment.rgb;
		opacity*=1.-smoothstep(.04,.65,face);
	}else if(style==5){
		col=pigment.rgb;
		opacity*=smoothstep(.02,.20,face);
	}else if(style==3){
		col=mix(col,vec3(.92,1.,.96),smoothstep(.63,1.,face)*.55);
		opacity*=mix(.48,.90,smoothstep(.08,.58,face));
	}else{
		// A soft edge on each true rounded cloud volume, not a sprite.
		opacity*=smoothstep(.03,.69,face);
	}
	ALBEDO=clamp(col,vec3(0.),vec3(1.));
	ALPHA=clamp(opacity,0.,1.);
}
