// Target-local digital corruption. A lease exists only during wand editing.
// Default zero for every other texture, including Remote pigment and HUD.
uniform float hack_distortion : hint_range(0.0, 1.0) = 0.0;
uniform float hack_glitch_phase = 0.0;
uniform int hack_glitch_style = 1;

float hack_hash(float x) { return fract(sin(x * 19.317 + 7.3) * 43758.5453); }
vec3 hack_palette(float v) {
	if (v<0.24) return vec3(.98,.13,.82);
	if (v<0.48) return vec3(.20,.90,1.0);
	if (v<0.72) return vec3(.46,.28,1.0);
	if (v<0.9) return vec3(1.0,.49,.89);
	return vec3(.93,.95,1.0);
}
float hack_rect(vec2 p,vec2 center,vec2 extent,vec2 aa) {
	vec2 distance_to_edge = abs(p-center)-extent*.5;
	vec2 mask = 1.0-smoothstep(-aa,aa,distance_to_edge);
	return mask.x*mask.y;
}
vec2 hack_distort_uv(vec2 uv, vec4 bounds) {
	// A mild, local registration jump only on the underlying source; color
	// blocks below are the primary glitch, not TV-like full-width tearing.
	if (hack_distortion<=0.001 || hack_glitch_style!=3) return uv;
	vec2 span=max(bounds.zw-bounds.xy,vec2(.0001));
	vec2 p=(uv-bounds.xy)/span;
	vec2 cell=floor(p*vec2(8.0,9.0));
	float clock=floor(hack_glitch_phase*9.0);
	float h=hack_hash(cell.x+cell.y*17.0+clock*29.0);
	if (h>.86) uv.x+=(hack_hash(h*71.0)*2.0-1.0)*span.x*.05*hack_distortion;
	return uv;
}
vec4 hack_blocks(vec4 base, vec2 uv, vec4 bounds) {
	if (hack_distortion<=0.001) return base;
	vec2 span=max(bounds.zw-bounds.xy,vec2(.0001));
	vec2 p=(uv-bounds.xy)/span;
	vec2 aa=clamp(fwidth(p)*.40,vec2(.001),vec2(.016));
	float clock=floor(hack_glitch_phase*12.0);
	float within=fract(hack_glitch_phase*12.0);
	float scan=mod(hack_glitch_phase*.70,1.35)-.175;
	vec3 paint=base.rgb;
	float coverage=0.0;
	for (int i=0; i<7; i++) {
		float n=float(i);
		float seed=clock*31.7+n*17.1;
		float r=hack_hash(seed), s=hack_hash(seed+1.0);
		vec2 center=vec2(.12+.76*r,.12+.76*s);
		vec2 extent=vec2(.06+.17*hack_hash(seed+2.0),.018+.048*hack_hash(seed+3.0));
		float alpha=0.76;
		if (hack_glitch_style==1) {
			// Chromatic file fragments: scattered short pixel bars.
			if(i>=5)continue;
			alpha=.84;
		} else if(hack_glitch_style==2) {
			// Corrupted scan seams: cyan and pink offset rails cross the image.
			if(i>=4)continue;
			center.y=scan+(n-1.5)*.05;
			extent=vec2(.22+.28*hack_hash(seed+2.0),.022+.027*hack_hash(seed+3.0));
			alpha=.78;
		} else if(hack_glitch_style==3) {
			// Broken tile fragments, alternate magenta/cyan and a tiny displacement.
			center=floor(center*vec2(9.0,11.0))/vec2(9.0,11.0)+vec2(.055,.045);
			extent=vec2(.054+.055*hack_hash(seed+2.0),.044+.051*hack_hash(seed+3.0));
			alpha=.73;
		} else if(hack_glitch_style==4) {
			// Isolated, deliberate large blocks with a thin chromatic lip.
			if(i>=3)continue;
			extent=vec2(.18+.18*hack_hash(seed+2.0),.052+.070*hack_hash(seed+3.0));
			alpha=.89;
		} else {
			// Running packet train: orderly, but broken into short multicolor bars.
			center.y=scan+(n-3.0)*.035;
			center.x=.18+.64*hack_hash(seed+4.0);
			extent=vec2(.07+.20*hack_hash(seed+2.0),.019+.023*hack_hash(seed+3.0));
			alpha=.80;
		}
		// Brief blank frames give breathing room, as in the 12-fps desktop tear.
		float gate=step(.17,hack_hash(seed+5.0));
		float core=hack_rect(p,center,extent,aa)*gate;
		float edge=hack_rect(p,center+vec2(.018,-.012),extent,aa)*gate;
		vec3 chroma=hack_palette(hack_hash(seed+6.0));
		vec3 echo=hack_palette(fract(hack_hash(seed+6.0)+.39));
		float opacity=hack_distortion*(.78+.22*(1.0-within));
		float fringe=max(edge-core,0.0)*.65*opacity;
		paint=mix(paint,echo,fringe);
		paint=mix(paint,chroma,core*alpha*opacity);
		coverage=max(coverage,max(core,edge));
	}
	// The creature's silhouette and alpha remain unchanged. No loose neon
	// confetti or background corruption: only its painted surface is affected.
	return vec4(paint,base.a);
}
