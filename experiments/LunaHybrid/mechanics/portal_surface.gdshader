shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_opaque;
uniform sampler2D other_view : filter_linear, repeat_disable;
uniform vec4 ring_color : source_color = vec4(.25,.76,1.,1.);
uniform bool connected = false;
uniform bool preview = false;
uniform bool valid_fit = true;
uniform float time_value = 0.;
uniform float blocked = 0.;
uniform float opening = 1.;
void fragment() {
	vec2 p = (UV-.5)*2.;
	float r=length(p);
	float a=atan(p.y,p.x);
	if(r>1.) discard;
	if(preview){
		float edge=smoothstep(.87,.91,r)*(1.-smoothstep(.97,1.,r));
		vec3 hue=valid_fit?vec3(.88,.81,1.):vec3(1.,.36,.40);
		ALBEDO=hue;
		ALPHA=.12+.80*edge;
	}else{
		float o=clamp(opening,0.,1.);
		float growth=1.-pow(1.-smoothstep(0.,1.,o),1.25);
		float extent=mix(.045,1.,growth);
		if(r>extent) discard;
		float rr=r/max(extent,.001);
		vec3 ink=mix(ring_color.rgb*.17,ring_color.rgb*.55,.24+.35*rr*rr);
		vec3 view=texture(other_view,UV).rgb;
		vec3 open=mix(view,ring_color.rgb,.10+.13*smoothstep(.55,.88,r));
		float edge=smoothstep(.79,.83,rr);
		float core=smoothstep(.84,.87,rr)*(1.-smoothstep(.94,.975,rr));
		ALBEDO=mix(connected?open:ink,ring_color.rgb*.43,edge);
		ALBEDO=mix(ALBEDO,ring_color.rgb,core);
		ALBEDO=mix(ALBEDO,ring_color.rgb,.20*smoothstep(.65,.78,r)*(1.-smoothstep(.78,.83,r)));
		ALBEDO=mix(ALBEDO,vec3(.99,.97,1.),.66*core*max(0.,sin(a*2.-time_value*3.)));
		ALBEDO=mix(ALBEDO,vec3(1.,.25,.36),blocked*core*.92);
		// The arrival is a brief flash at one point, then the whole
		// fitted ellipse expands together: no rotating or winding seam.
		float flash=1.-smoothstep(.0,.24,o);
		float settle=1.-smoothstep(.10,.82,o);
		float soft_rim=smoothstep(.64,.90,rr)*(1.-smoothstep(.94,1.,rr));
		float seed=(1.-smoothstep(.08,.95,rr))*flash;
		ALBEDO=mix(ALBEDO,ring_color.rgb,seed*.70+soft_rim*settle*.22);
		ALBEDO=mix(ALBEDO,vec3(.99,.97,1.),clamp(seed*.86+core*settle*.75,0.,1.));
		ALPHA=mix(.78,1.,smoothstep(.0,.17,o));
	}
}
