shader_type spatial;
render_mode unshaded,cull_disabled,shadows_disabled,fog_disabled;
uniform bool waterfall=false;
uniform float time=0.;
uniform sampler2D fall_swatch : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 wp;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);vec2 u=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x),u.y);}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	if(waterfall){
		float u=UV.x;
		float v=UV.y;
		float stream=sin((u+.012*sin(22.*v-5.*time))*53.)*.5+.5;
		float dash=noise(vec2(u*44.,v*9.-time*2.7));
		vec3 painted=texture(fall_swatch,vec2(u*.72+.08*sin(v*9.-time*2.),v*.72-time*.40)).rgb;
		vec3 flow=mix(vec3(.025,.55,.88),vec3(.05,.87,.96),smoothstep(.08,.84,stream));
		vec3 blue=mix(painted,flow,.30);
		blue=mix(blue,vec3(.76,.98,.99),smoothstep(.87,.97,stream)*smoothstep(.25,.62,dash));
		float foam=smoothstep(.81,1.,v)*smoothstep(.32,.68,noise(vec2(u*22.,v*10.-time*1.9)));
		ALBEDO=mix(blue,vec3(.88,.99,1.),foam);
	}else{
		vec2 p=wp.xz;
		float r=sin(p.x*3.1+p.y*5.2+.65*sin(p.x*5.-time*.7)-time*1.7);
		float wave=smoothstep(.83,.97,r)*smoothstep(.47,.72,noise(p*3.+vec2(0.,time*.24)));
		vec3 col=mix(vec3(.03,.61,.90),vec3(.05,.82,.93),noise(p*1.8-vec2(time*.23,0.)));
		ALBEDO=mix(col,vec3(.80,.98,1.),wave*.9);
	}
}
