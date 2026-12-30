shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
varying vec3 tint;
varying vec3 wn;
varying vec3 pos;
uniform float wind = 0.;
void vertex(){
	tint = COLOR.rgb;
	wn = MODEL_NORMAL_MATRIX * NORMAL;
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	VERTEX.x += UV.y*(.018*sin(2.4*wind+pos.z*2.+pos.x*1.6)+.012*sin(3.2*wind+pos.z*.75));
}
void fragment(){
	vec3 n=normalize(wn);
	float d=dot(n,normalize(vec3(-.44,.853,.32)));
	float garden=step(tint.r,tint.g);
	float scallop=sin(pos.x*8.+pos.z*4.)*sin(pos.y*9.-pos.x*2.6);
	d+=.13*scallop*garden;
	vec3 low=tint*vec3(.69,.736,.86)+vec3(.018,.012,.055);
	low=mix(low,low*vec3(.62,.95,1.08)+vec3(.0,.03,.06),garden);
	vec3 mid=tint*vec3(.969,.961,.979);
	vec3 high=tint*vec3(1.074,1.053,1.)+vec3(.064,.037,.008);
	vec3 col=mix(low,mid,smoothstep(-.17,-.084,d));
	col=mix(col,high,smoothstep(.51,.61,d));
	// Leaf colour is organised by whole masses. Dark teal stays on the
	// underside, and pale, unoutlined tufts share the field's warm light.
	float top=smoothstep(-.26,.28,d+.041*scallop);
	vec3 shade=mix(tint,tint*vec3(.59,.83,.97)+vec3(.0,.012,.065),.74);
	vec3 leaf=mix(shade,tint,top);
	leaf+=vec3(.045,.037,.006)*smoothstep(.69,.77,d);
	if(tint.g>tint.r && tint.g>tint.b*.58 && tint.b<.64){
		col=leaf;
	}
	if(UV.x<.025){col=tint;}
	if(tint.r>.88 && tint.g>.51 && tint.b>.65){col=mix(col,tint,.76);}
	ALBEDO=col;
}
