shader_type canvas_item;
// Approved wand effect: brief rolling left-to-right displacement of real
// painted tiles. The source is captured at cel resolution from the actual
// target material, so no palette-, species-, or atlas-specific branch is needed.
uniform sampler2D sprite_tex : filter_linear, repeat_disable;
uniform float burst : hint_range(0,1) = 0.0;
uniform float layout = 1.0;
uniform float scan_clock = 0.0;
uniform vec4 contour_ink : source_color = vec4(.3,.8,1.,1.);
uniform float strength = .55;
varying vec4 tint;
const vec2 GRID=vec2(16.,15.);
float hash21(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
bool inside(vec2 p) { return all(greaterThanEqual(p,vec2(0.))) && all(lessThanEqual(p,vec2(1.))); }
vec4 painted_sample(vec2 uv) {
	if (!inside(uv)) return vec4(0.);
	vec4 s=texture(sprite_tex,uv);
	// A transparent viewport composites its RGB against transparent black.
	// Undo premultiplication before the main world composites this cel.
	s.rgb=clamp(s.rgb/max(s.a,.00001),vec3(0.),vec3(1.));
	return s;
}
vec2 rotate2(vec2 a,float angle) {
	float c=cos(angle),s=sin(angle);
	return vec2(c*a.x-s*a.y,s*a.x+c*a.y);
}
// x/y = displacement; z = scale, w = tile rotation. Individual tile
// trajectories are smooth, deterministic and reversible within each burst.
vec4 trajectory(vec2 cell,vec2 anchor) {
	float id=hash21(cell+vec2(layout,4.));
	float t=smoothstep(.02+id*.20,.92-id*.12,burst);
	// Travel horizontally left-to-right; minor row offset keeps the living
	// wave organic rather than a mechanical scan line.
	float phase=anchor.x+anchor.y*.095;
	float wave=sin(phase*8.9-scan_clock*15.);
	float local_t=t*(.40+.60*pow(.5+.5*wave,2.));
	vec2 delta=vec2(.11+.06*cos(phase*6.),-.15*wave)*local_t+
		vec2(-.035,.035)*sin(PI*t);
	float scale=1.-.19*local_t;
	float angle=(id-.5)*.32*local_t;
	float cluster=sin(anchor.x*12.+layout)*cos(anchor.y*9.+layout*.54);
	float active=smoothstep(-.65,.42,cluster+id*.53)*mix(.48,1.,id);
	vec2 jitter=vec2(hash21(cell+vec2(layout,82.))-.5,hash21(cell+vec2(72.,layout))-.5)*.045*t;
	delta=(delta+jitter)*strength*active;
	return vec4(delta,mix(1.,scale,strength*active*.55),angle*strength*active);
}
float bar(float p,float a,float b) {
	return smoothstep(a-.024,a+.024,p)*(1.-smoothstep(b-.024,b+.024,p));
}
vec4 digit_shape(vec2 f,float id) {
	// Binary symbols occupy only selected gaps; no dark or flat color layer.
	vec2 g=f+.5;
	float z=max(max(bar(g.y,.12,.25),bar(g.y,.75,.88))*bar(g.x,.18,.81),
		max(bar(g.x,.15,.32),bar(g.x,.67,.84))*bar(g.y,.19,.82));
	float one=max(bar(g.x,.40,.61)*bar(g.y,.13,.86),bar(g.y,.12,.25)*bar(g.x,.25,.58));
	one=max(one,bar(g.y,.73,.87)*bar(g.x,.24,.78));
	float coverage=mix(z,one,step(.52,id));
	vec3 color=mix(vec3(.08,.47,.98),vec3(.12,.94,.98),1.-smoothstep(-.35,.85,f.y));
	return vec4(color,coverage);
}
void vertex() {
	tint=COLOR;
	VERTEX+=(UV-.5)/TEXTURE_PIXEL_SIZE*(.48*burst);
}
void fragment() {
	vec2 p=(UV-.5)*(1.+.48*burst)+.5;
	vec4 result=vec4(0.);
	if (burst<.004) {
		result=painted_sample(p);
	} else {
		// The nearest candidate original tile can be at most three cells
		// away in the coarse grid; avoid iterating the entire sprite.
		vec2 near_cell=floor(p*GRID);
		float best_depth=-100.;
		vec4 best=vec4(0.);
		for(int j=-3;j<=3;j++) {
			for(int i=-3;i<=3;i++) {
				vec2 cell=near_cell+vec2(float(i),float(j));
				if (any(lessThan(cell,vec2(0.))) || any(greaterThanEqual(cell,GRID))) continue;
				vec2 a=(cell+.5)/GRID;
				vec4 pose=trajectory(cell,a);
				vec2 center=a+pose.xy;
				vec2 sample_local=rotate2(p-center,-pose.w)/pose.z;
				vec2 f=sample_local*GRID;
				if (max(abs(f.x),abs(f.y))>.65) continue;
				float id=hash21(cell+vec2(51.,layout));
				float local_depth=pose.z+id*.08+pose.y*.13;
				vec4 part=vec4(0.);
				if (max(abs(f.x),abs(f.y))<=.5) {
					// The actual square tile texture from this exact cell.
					part=painted_sample(a+sample_local);
					if (length(pose.xy)>.023) {
						float exposed=smoothstep(.22,.85,burst)*step(.70,id);
						part.a*=1.-exposed*.45;
					}
				} else if (burst>.24 && texture(sprite_tex,a).a>.70 && length(pose.xy)>.035) {
					// Thin shaded blue side faces on a sparse subset of
					// displaced tiles. Cyan faces never tint the source paint.
					float side=bar(f.x,.47,.61)*bar(f.y,-.43,.5);
					float top=bar(f.y,-.61,-.47)*bar(f.x,-.42,.5);
					float coverage=max(side,top)*step(.70,id)*smoothstep(.2,.8,burst);
					vec3 chip=mix(vec3(.035,.46,.88),vec3(.13,.91,.98),top);
					part=vec4(chip,coverage);
				}
				if(part.a>.035 && local_depth>best_depth) {
					best_depth=local_depth;
					best=part;
				}
			}
		}
		// A few isolated cyan 0/1s and miniature data squares occupy the
		// exposed core cells while painted tiles are away.
		vec4 data=vec4(0.);
		if (inside(p)) {
			vec2 cell=floor(p*GRID);
			vec2 a=(cell+.5)/GRID;
			float id=hash21(cell+vec2(layout,17.));
			if(texture(sprite_tex,a).a>.64 && id>.74) {
				vec2 f=(p-a)*GRID/.76;
				if(max(abs(f.x),abs(f.y))<.52) {
					float tick=hash21(cell+vec2(floor(scan_clock*14.),layout));
					data=digit_shape(f,tick);
					if (id>.93) {
						data.rgb=mix(vec3(.075,.52,.97),vec3(.15,.94,.99),1.-smoothstep(-.4,.4,f.y));
						data.a=bar(f.x,-.30,.30)*bar(f.y,-.30,.30);
					}
					data.a*=smoothstep(.10,.52,burst)*mix(.48,.96,tick);
				}
			}
		}
		// Retain the identity and footprint of the creature while its surface flickers.
		vec4 original=painted_sample(p);
		float lum=dot(original.rgb,vec3(.2126,.7152,.0722));
		float reveal=smoothstep(.02,.38,burst);
		// 02 Living light, exactly matching the current rainbow outline.
		vec3 shade=mix(contour_ink.rgb*.66,mix(contour_ink.rgb,vec3(1.),.67),lum);
		vec4 core=vec4(shade,original.a*.96*reveal);
		data.a=clamp(data.a,0.,1.);
		float da=data.a+core.a*(1.-data.a);
		vec3 drgb=(data.rgb*data.a+core.rgb*core.a*(1.-data.a))/max(da,.00001);
		float alpha=best.a+da*(1.-best.a);
		vec3 rgb=(best.rgb*best.a+drgb*da*(1.-best.a))/max(alpha,.00001);
		result=vec4(rgb,alpha);
	}
	COLOR=result*tint;
}
