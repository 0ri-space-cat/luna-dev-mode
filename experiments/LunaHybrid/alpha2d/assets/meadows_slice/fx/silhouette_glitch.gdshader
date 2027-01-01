shader_type canvas_item;
// Shared silhouette-preserving digital glitch, capturing actual painted cel.
varying vec4 tint;
uniform sampler2D sprite_tex : filter_linear,repeat_disable;

uniform float phase=-1.0;
uniform float layout=1.0;
uniform float strength=.55;
uniform bool preserve_colors=false;
float hash(float n){return fract(sin(n*127.1+layout*79.3)*43758.5453);}
vec4 shape(vec2 p){
	if(min(p.x,p.y)<0.0||max(p.x,p.y)>1.0)return vec4(0.0);
	vec4 s=texture(sprite_tex,p);
	s.rgb=clamp(s.rgb/max(s.a,.00001),vec3(0.),vec3(1.));
	return s;
}
void vertex(){
	tint=COLOR;
	VERTEX+=(UV-.5)/TEXTURE_PIXEL_SIZE*.48;
}
void fragment(){
	vec2 source_size=1.0/TEXTURE_PIXEL_SIZE;
	vec2 uv=(UV-0.5)*1.48+0.5;
	vec4 source=shape(uv);
	if(phase<0.0||phase>=1.0){
		COLOR=source*tint;
	}else{
		float frame=floor(phase*8.0);
		float p=(frame+0.5)/8.0;
		float e=1.0;
		float stepframe=frame;
		float ghost=0.0;
		if(frame==0.0 || frame==2.0 || frame==3.0 || frame==6.0){ghost=1.0;}
		if(frame==5.0){ghost=0.55;}
		float peak=1.0;
		if(frame==0.0 || frame==6.0){peak=0.70;}
		if(frame==7.0){peak=0.84;}
		float pixel=mix(1.0,2.1,e);
		vec2 q=(floor(uv*source_size/pixel)+0.5)*pixel/source_size;
		vec4 core=shape(q);
		// Shape remains in its exact original place. Only quantization affects edge.
		float main_a=mix(source.a,core.a,0.55*e);
		float row=floor(uv.y*source_size.y/2.5);
		// Static, low-contrast surface grain, never a traversing bar. Antialias
		// the fine texture when the source cel is rendered at small game scale.
		float coord=uv.y*source_size.y/2.5;
		float detail=1.0-smoothstep(.22,.85,fwidth(coord));
		float row_mix=1.0-(.5+.5*cos(coord*TAU))*.045*detail;
		float lineband=hash(row+layout)*detail;
		vec3 blue=vec3(0.36,0.85,1.0);
		vec3 white=vec3(0.91,1.0,1.0);
		float lum=dot(source.rgb,vec3(0.299,0.587,0.114));
		vec3 light=mix(blue,white,0.50+0.38*lum);
		light=mix(light,vec3(0.67,1.0,0.90),lineband*0.025);
		light*=row_mix;
		vec3 inner=mix(source.rgb,light,peak*0.94);
		inner=mix(inner,light,0.38*e);
		if(preserve_colors)inner=mix(source.rgb,core.rgb,0.13*core.a);
		float magdist=(0.013+0.025*pow(sin(p*17.0),2.0))*mix(.82,1.15,clamp((strength-.42)/.22,0.,1.));
		vec2 off=vec2(-magdist,0.017)*ghost;
		float ma=shape(uv-off).a*ghost*0.94;
		float ca=shape(uv+off*0.55).a*e*0.52;
		float spread=0.0;
		for(int j=0;j<12;j++){
			float theta=float(j)*0.523599;
			spread+=shape(uv+vec2(cos(theta),sin(theta))*0.036).a;
		}
		float halo=max(0.0,spread/12.0-main_a)*e*0.48;
		vec3 back=vec3(0.78,0.20,0.92);
		back=mix(back,blue,step(ma,ca));
		float back_a=max(halo,max(ma,ca));
		float a=main_a+back_a*(1.0-main_a);
		vec3 rgb=(inner*main_a+back*back_a*(1.0-main_a))/max(a,0.001);
		COLOR=vec4(rgb,a)*tint;
	}
}
