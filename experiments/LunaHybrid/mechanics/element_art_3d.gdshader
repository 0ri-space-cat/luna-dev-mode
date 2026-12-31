shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 stop_point;
uniform vec3 start_point;
uniform vec3 forward_axis=vec3(1.,0.,0.);
uniform int style=0;
varying vec3 world_p;
varying vec3 pigment;
void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	pigment=COLOR.rgb;
}
void fragment(){
	if(dot(world_p-stop_point,forward_axis)>.006 || dot(world_p-start_point,forward_axis)<-.012)discard;
	float face=abs(dot(normalize(NORMAL),normalize(VIEW)));
	float toy=dot(normalize(NORMAL),normalize(vec3(-.32,.61,.72)));
	float shade=mix(.88,1.05,smoothstep(-.40,.36,toy));
	vec3 col=pigment*shade;
	if(style==0){
		// Graphic bands on the real surface. All reds, oranges and golds
		// are painted onto the actual rolling lobes; no shiny plastic.
		float heat=clamp((pigment.g-.20)/.75,0.,1.);
		float edge=smoothstep(.03,.33,face);
		vec3 red=vec3(.85,.12,.17);
		vec3 orange=vec3(1.,.34,.075);
		vec3 amber=vec3(1.,.64,.15);
		vec3 yellow=vec3(1.,.90,.43);
		col=mix(red,orange,smoothstep(.08,.38,heat));
		col=mix(col,amber,smoothstep(.30,.65,heat));
		col=mix(col,yellow,smoothstep(.57,.96,heat));
		col=mix(red,col,edge);
	}else if(style==1){
		// Crisp saturated blue on the bevel and paler chalk/ice facets.
		col=mix(vec3(.20,.40,.76),col,smoothstep(.04,.31,face));
		col=mix(col,vec3(.92,.99,1.),smoothstep(.72,.93,face)*.22);
	}else if(style==7){
		// Opaque white sphere and coloured surface arcs share one depth buffer.
		// Short ball only: fine cobalt edge and clean white disc; surface
		// discharge threads keep their saturated colour and use real depth.
		vec3 edge=mix(vec3(.28,.42,.90),vec3(.62,.86,1.),smoothstep(.03,.13,face));
		col=pigment.r>.98 ? mix(edge,vec3(1.),smoothstep(.12,.28,face)) : pigment;
	}else if(style==2){
		float core=smoothstep(.55,.78,face);
		vec3 charge=mix(vec3(.37,.21,.76),vec3(.57,.48,.97),smoothstep(.05,.4,face));
		charge=mix(charge,pigment,smoothstep(.36,.6,face));
		col=mix(charge,vec3(.99,.985,1.),core*(.56+.44*pigment.r));
	}else if(style==4 || style==6){
		// Shape-driven emissive-looking nested bands on a real closed
		// flame volume. No material sheen, painted pattern or texture.
		float f=face*(style==6?mix(.68,1.,pigment.r):1.);
		vec3 red=vec3(.95,.055,.028);
		vec3 orange=vec3(1.,.36,.018);
		vec3 gold=vec3(1.,.72,.065);
		vec3 sun=vec3(1.,.94,.37);
		col=mix(red,orange,smoothstep(.32,.43,f));
		col=mix(col,gold,smoothstep(.49,.61,f));
		col=mix(col,sun,smoothstep(.66,.77,f));
		if(style==6)col=mix(col,vec3(1.,.99,.74),smoothstep(.73,.96,f)*pigment.r*.78);
	}else if(style==5){
		// Small, hot multi-lobed blast: orange rim and a pale bright
		// yellow interior, readable on the sunlit meadow.
		col=mix(vec3(.99,.31,.06),vec3(1.,.69,.13),smoothstep(.14,.37,face));
		col=mix(col,vec3(1.,.90,.43),smoothstep(.36,.65,face));
		col=mix(col,vec3(1.,.99,.79),smoothstep(.58,.83,face));
	}
	ALBEDO=clamp(col,vec3(0.),vec3(1.));
}
