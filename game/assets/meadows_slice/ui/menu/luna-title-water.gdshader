shader_type canvas_item;
render_mode unshaded;

float window_mask(vec2 p, vec2 lo, vec2 hi) {
	vec2 enter = smoothstep(lo, lo + vec2(5.0), p);
	vec2 leave = vec2(1.0) - smoothstep(hi - vec2(5.0), hi, p);
	return enter.x * enter.y * leave.x * leave.y;
}

float star(vec2 p, vec2 position, float phase) {
	vec2 d = abs(p - position);
	float rays = max(exp(-d.x * 0.8 - d.y * 0.17), exp(-d.x * 0.17 - d.y * 0.8));
	float flicker = pow(max(0.0, sin(TIME * 2.45 + phase)), 5.0);
	return rays * flicker * (1.0 - smoothstep(16.0, 25.0, length(d)));
}

void fragment() {
	vec2 px = UV * vec2(1280.0,720.0);
	vec4 still = texture(TEXTURE, UV);
	// Geometry windows and a color gate keep the silhouettes and buttons still.
	float water = smoothstep(0.12,0.28, min(still.g,still.b) - still.r);
	float falls = max(window_mask(px,vec2(562.0,174.0),vec2(593.0,238.0)),
		window_mask(px,vec2(625.0,442.0),vec2(648.0,521.0)));
	falls = max(falls,window_mask(px,vec2(936.0,427.0),vec2(991.0,503.0)));
	falls = max(falls,window_mask(px,vec2(1133.0,321.0),vec2(1181.0,430.0)));
	falls = max(falls,window_mask(px,vec2(1197.0,193.0),vec2(1237.0,337.0)));
	float pond = window_mask(px,vec2(869.0,500.0),vec2(1111.0,590.0));
	float ribbon_phase = px.y*0.13 - TIME*7.0 + px.x*0.052 + sin(px.x*0.22)*0.46;
	float wave_phase = px.x*0.088 + px.y*0.263 - TIME*5.2;
	vec2 offset = vec2((sin(wave_phase)*2.9 + sin(px.y*.21 + TIME*3.1)*1.25)*pond,
		sin(ribbon_phase)*3.2*falls + sin(wave_phase)*0.8*pond);
	vec3 moving = texture(TEXTURE,UV+offset*TEXTURE_PIXEL_SIZE).rgb;
	float current = clamp(falls + pond,0.0,1.0)*water;
	vec3 rgb = mix(still.rgb,moving,current*0.84);
	// Descending highlights on the falls, and thin diagonal reflections in the pond.
	float edgefoam = pow(max(0.0, sin(ribbon_phase)),5.0) * (0.66 + 0.34*sin(px.x*0.6+TIME*3.2));
	float wavecrest = pow(max(0.0, sin(wave_phase)),10.0) * (0.53 + 0.47*sin(px.x*0.043 + TIME*1.9));
	float glints = water*(edgefoam*falls*0.23 + wavecrest*pond*0.20);
	rgb = mix(rgb,vec3(0.49,0.95,1.0),clamp(glints,0.0,0.24));
	float stars = star(px,vec2(1032.0,267.0),0.25) + star(px,vec2(1120.0,80.0),2.7)
		+ star(px,vec2(53.0,226.0),4.3);
	rgb += stars * vec3(0.22,0.17,0.30);
	COLOR = vec4(rgb,still.a);
}
