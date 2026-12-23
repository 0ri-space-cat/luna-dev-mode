shader_type canvas_item;
render_mode unshaded;
uniform sampler2D source_sheet : filter_linear, repeat_disable;
uniform vec4 sheet_region=vec4(0.,0.,1.,1.);
vec4 read_pixel(vec2 at){
	vec2 pixel=1.0/vec2(textureSize(source_sheet,0));
	vec2 lo=sheet_region.xy;
	vec2 hi=lo+sheet_region.zw;
	if(any(lessThan(at,lo))||any(greaterThan(at,hi))) return vec4(0.);
	return texture(source_sheet,clamp(at,lo+pixel*.5,hi-pixel*.5));
}
float lum(vec3 c){return dot(c,vec3(.299,.587,.114));}
void fragment(){
	vec4 src=read_pixel(UV);
	vec2 px=max(vec2(length(dFdx(UV)),length(dFdy(UV))),TEXTURE_PIXEL_SIZE);
	vec4 e=read_pixel(UV+vec2(px.x*3.0,0.));
	vec4 w=read_pixel(UV-vec2(px.x*3.0,0.));
	vec4 n=read_pixel(UV-vec2(0.,px.y*3.0));
	vec4 s=read_pixel(UV+vec2(0.,px.y*3.0));
	float boundary=smoothstep(.035,.65,src.a-min(min(e.a,w.a),min(n.a,s.a)));
	vec4 e1=read_pixel(UV+vec2(px.x*1.45,0.));
	vec4 w1=read_pixel(UV-vec2(px.x*1.45,0.));
	vec4 n1=read_pixel(UV-vec2(0.,px.y*1.45));
	vec4 s1=read_pixel(UV+vec2(0.,px.y*1.45));
	float edge=max(abs(lum(e1.rgb)-lum(w1.rgb)),abs(lum(n1.rgb)-lum(s1.rgb)));
	float inner=smoothstep(.10,.40,edge)*min(min(e1.a,w1.a),min(n1.a,s1.a));
	// No recoloured source pixels, no simulated strut pattern, only dark
	// silhouette and subdued internal ink plus the crisp neon boundary.
	vec3 fill=vec3(.008,.025,.052);
	vec3 lines=mix(fill,vec3(.045,.40,.50),inner*.90);
	COLOR=vec4(mix(lines,vec3(.28,.90,.96),boundary),smoothstep(.06,.68,src.a));
}
