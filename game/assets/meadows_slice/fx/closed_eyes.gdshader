shader_type canvas_item;
render_mode unshaded;
uniform sampler2D world_screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount : hint_range(0.0,1.0)=0.0;
uniform vec2 focus_uv=vec2(0.5);
uniform float focus_radius=0.20;
uniform float edge_softness=0.075;
float luma(vec3 x){return dot(x,vec3(.2126,.7152,.0722));}
float lum_at(vec2 uv){return luma(textureLod(world_screen,uv,0.0).rgb);}
float blur_at(vec2 uv,vec2 pixel){
	float v=lum_at(uv)*.28;
	v+=.12*(lum_at(uv+vec2(pixel.x,0.0))+lum_at(uv-vec2(pixel.x,0.0))+lum_at(uv+vec2(0.0,pixel.y))+lum_at(uv-vec2(0.0,pixel.y)));
	v+=.06*(lum_at(uv+pixel)+lum_at(uv-pixel)+lum_at(uv+vec2(pixel.x,-pixel.y))+lum_at(uv+vec2(-pixel.x,pixel.y)));
	return v;
}
float soft_field(vec2 p,float width,float height){
	vec2 q=p/vec2(width,height);
	return exp(-dot(q,q)*1.65);
}
float contour(vec2 at, vec2 offset){
	float gx=lum_at(at+vec2(offset.x,0.0))-lum_at(at-vec2(offset.x,0.0));
	float gy=lum_at(at+vec2(0.0,offset.y))-lum_at(at-vec2(0.0,offset.y));
	return length(vec2(gx,gy));
}
void fragment(){
	vec3 original=textureLod(world_screen,SCREEN_UV,0.0).rgb;
	vec2 aspect=vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.0);
	vec2 p=(SCREEN_UV-focus_uv)*aspect;
	vec2 pixel=SCREEN_PIXEL_SIZE*(.009/SCREEN_PIXEL_SIZE.y);
	float sharp=luma(original);
	float soft=blur_at(SCREEN_UV,pixel);
	float ink=soft_field(p,focus_radius*1.28,focus_radius*1.45);
	float edge=smoothstep(.055,.30,contour(SCREEN_UV,SCREEN_PIXEL_SIZE*1.8));
	float inv=pow(1.0-mix(soft,sharp,.8),1.65);
	float memory=.025+.60*inv+.08*edge;
	float gray=.012+ink*memory;
	vec3 closed=vec3(gray*.97,gray,gray*1.04);
	float desat=smoothstep(0.0,.62,amount);
	vec3 fading=mix(original,vec3(sharp),desat);
	float blend=smoothstep(.05,1.0,amount);
	COLOR=vec4(mix(fading,closed,blend),1.0);
}
