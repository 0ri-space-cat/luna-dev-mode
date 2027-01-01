shader_type canvas_item;
render_mode unshaded;
uniform int cel = 0;
varying vec4 tint;
void vertex(){tint=COLOR;}
float inside(vec2 p){return step(0.,min(p.x,p.y))*step(max(p.x,p.y),1.);}
void fragment(){
	vec4 original=texture(TEXTURE,UV);
	if(cel==0||cel==4||cel==7||cel==11){COLOR=original*tint;}
	else{
		float step_frame=float(cel);
		vec2 pixel=TEXTURE_PIXEL_SIZE*2.0;
		vec2 q=(floor(UV/pixel)+.5)*pixel;
		vec4 pixelated=texture(TEXTURE,clamp(q,vec2(0.),vec2(1.)))*inside(q);
		float alpha=mix(original.a,pixelated.a,.30);
		float offset=.013+abs(sin(step_frame*5.7))*.014;
		vec2 d=vec2(offset,cos(step_frame*3.1)*.008);
		float ma=(texture(TEXTURE,clamp(UV-d,vec2(0.),vec2(1.))).a*inside(UV-d))*.65;
		float ca=(texture(TEXTURE,clamp(UV+d*.65,vec2(0.),vec2(1.))).a*inside(UV+d*.65))*.48;
		float ghost=max(ma,ca);
		float a=alpha+ghost*(1.-alpha);
		vec3 blue=vec3(.39,.89,1.);
		vec3 lilac=vec3(.86,.30,.95);
		// The creature keeps its exact original colors; only displaced edges glitch.
		vec3 front=mix(original.rgb,pixelated.rgb,.18*pixelated.a);
		vec3 behind=mix(lilac,blue,step(ma,ca));
		COLOR=vec4((front*alpha+behind*ghost*(1.-alpha))/max(a,.001),a)*tint;
	}
}
