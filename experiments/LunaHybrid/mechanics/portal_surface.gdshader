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
		float extent=mix(.055,1.,smoothstep(0.,.83,o));
		if(r>extent) discard;
		float rr=r/max(extent,.001);
		vec3 ink=mix(ring_color.rgb*.17,ring_color.rgb*.55,.36+.22*cos(a*3.+r*7.-time_value*2.));
		vec3 view=texture(other_view,UV).rgb;
		vec3 open=mix(view,ring_color.rgb,.10+.13*smoothstep(.55,.88,r));
		float edge=smoothstep(.79,.83,rr);
		float core=smoothstep(.84,.87,rr)*(1.-smoothstep(.94,.975,rr));
		ALBEDO=mix(connected?open:ink,ring_color.rgb*.43,edge);
		ALBEDO=mix(ALBEDO,ring_color.rgb,core);
		ALBEDO=mix(ALBEDO,ring_color.rgb,.20*smoothstep(.65,.78,r)*(1.-smoothstep(.78,.83,r)));
		ALBEDO=mix(ALBEDO,vec3(.99,.97,1.),.66*core*max(0.,sin(a*2.-time_value*3.)));
		ALBEDO=mix(ALBEDO,vec3(1.,.25,.36),blocked*core*.92);
		// An unfurling two-turn energy ribbon expands from the seed.
		// Its bright tip sweeps around the real ellipse and dissolves as
		// the stable live rim takes over. The disc behind follows the seam
		// rather than popping onto the surface before the pulse arrives.
		float fade=1.-smoothstep(.69,1.,o);
		float phase=a-rr*10.4-o*13.8;
		float filament=pow(max(0.,cos(phase)),13.);
		float faint=pow(max(0.,cos(phase+2.10)),6.)*.42;
		float rim=core*(.65+.35*cos(a-o*16.));
		vec3 energy=mix(ring_color.rgb,vec3(.99,.97,1.),clamp(filament*.84+rim*.27,0.,1.));
		float intensity=clamp(filament+faint+rim+.18,0.,1.);
		ALBEDO=mix(ALBEDO,energy,fade*intensity);
		ALPHA=mix(.30+.70*intensity,1.,smoothstep(.45,1.,o));
	}
}
