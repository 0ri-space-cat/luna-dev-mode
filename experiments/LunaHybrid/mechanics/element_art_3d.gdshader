shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D cel : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 stop_point;
uniform vec3 forward_axis = vec3(1.,0.,0.);
uniform float opacity = 1.;
uniform bool clip_end = true;
uniform bool fire_tail = false;
varying vec3 world_p;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	// Source-resolution area sampling, just as in the authored 2D
	// renderer. Small shards must not become noisy white dotted pixels.
	vec2 uv=UV;
	if(fire_tail){
		uv.x=uv.x<.18?uv.x/.18*.32:.32+(uv.x-.18)/.82*.68;
	}
	vec2 dx=dFdx(uv);
	vec2 dy=dFdy(uv);
	vec2 dims=vec2(textureSize(cel,0));
	float footprint=max(length(dx*dims),length(dy*dims));
	vec4 ink=texture(cel,uv);
	if(footprint>1.){
		int grid=footprint>8.?8:4;
		float count=float(grid);
		vec4 sum=vec4(0.);
		for(int j=0;j<8;j++){
			if(j>=grid)break;
			for(int i=0;i<8;i++){
				if(i>=grid)break;
				vec2 p=uv+dx*((float(i)+.5)/count-.5)+dy*((float(j)+.5)/count-.5);
				if(all(greaterThanEqual(p,vec2(0.))) && all(lessThanEqual(p,vec2(1.)))){
					vec4 c=texture(cel,p);
					sum+=vec4(c.rgb*c.a,c.a);
				}
			}
		}
		vec4 pm=mix(vec4(ink.rgb*ink.a,ink.a),sum/(count*count),smoothstep(1.,2.,footprint));
		ink=vec4(pm.rgb/max(pm.a,.00001),pm.a);
	}
	if(ink.a<.004) discard;
	if(clip_end && dot(world_p-stop_point,forward_axis)>.006) discard;
	ALBEDO=ink.rgb;
	ALPHA=ink.a*opacity;
}
