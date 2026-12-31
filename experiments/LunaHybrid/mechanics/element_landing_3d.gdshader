shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_prepass_alpha;
uniform int kind = 0;
varying vec4 ink;
void vertex(){ink=COLOR;}
void fragment(){
	float face=abs(dot(normalize(NORMAL),normalize(VIEW)));
	vec3 col=ink.rgb;
	if(kind==0){
		// Flame colors belong to the rounded surface, with a warm ink edge.
		col=mix(vec3(.87,.10,.08),col,smoothstep(.04,.40,face));
		col=mix(col,vec3(1.,.98,.70),smoothstep(.76,.97,face)*smoothstep(.47,.90,ink.g)*.42);
	}else if(kind==1){
		col=mix(vec3(.22,.49,.79),col,smoothstep(.06,.32,face));
	}else if(kind==2){
		col=mix(vec3(.18,.57,.91),col,smoothstep(.08,.58,face));
	}else{
		col*=mix(.78,1.08,smoothstep(-.4,.6,dot(normalize(NORMAL),normalize(vec3(-.25,.78,.58)))));
	}
	ALBEDO=clamp(col,vec3(0.),vec3(1.));
	ALPHA=ink.a*(kind==3?smoothstep(.03,.68,face):1.);
}
