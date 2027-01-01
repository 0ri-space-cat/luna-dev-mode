// Authored artwork region masks drive distinct motion laws, not collision or screen rain.
uniform sampler2D region_mask:filter_linear,repeat_disable;
uniform bool code_enabled=true;
uniform float code_intensity:hint_range(0.0,1.0)=.7;
const vec3 code_ink=vec3(.17,.79,.93);
float code_hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
int code_glyph_bits(int g){
 if(g==0)return 1022367;if(g==1)return 935012;if(g==2)return 988807;if(g==3)return 493191;
 if(g==4)return 561049;if(g==5)return 493343;if(g==6)return 431902;if(g==7)return 140431;
 if(g==8)return 431766;if(g==9)return 495254;if(g==10)return 28512;if(g==11)return 616041;
 if(g==12)return 61680;if(g==13)return 70216;if(g==14)return 270628;return 149570;
}
float code_shape(vec2 within,int g){
 vec2 f=(within-.5)*1.48+.5;
 if(f.x<0.0||f.x>=1.0||f.y<0.0||f.y>=1.0)return 0.0;
 ivec2 px=ivec2(floor(f*vec2(4.0,5.0)));
 int bit=px.x+px.y*4;
 return float((code_glyph_bits(g)>>bit)&1);
}
float rock_stream(vec2 pos){
 vec2 p=pos/vec2(25.0,22.0);
 float col=floor(p.x),seed=code_hash(vec2(col,3.8));
 if(code_hash(vec2(col,12.3))>.53)return 0.0;
 p.y-=TIME*(1.1+seed*.8)+seed*31.0;
 vec2 cell=floor(p);float trail=mod(cell.y+17.0*seed,14.0);
 if(trail>5.0)return 0.0;
 int sym=int(floor(code_hash(cell+vec2(floor(TIME*.55),0.0))*16.0));
 return code_shape(fract(p),sym)*(.10+.43*(1.0-smoothstep(0.0,5.0,trail)));
}
float water_shimmer(vec2 pos){
 // The water symbols are anchored in the painted surface, horizontal/compressed,
 // with their brightness changing and slight wave motion, never falling like rain.
 vec2 p=pos/vec2(34.0,20.0);vec2 cell=floor(p);
 float seed=code_hash(cell+vec2(11.0,5.0));if(seed>.48)return 0.0;
 float wave=.5+.5*sin(TIME*1.65+cell.x*.38+cell.y*.64+seed*3.0);
 int sym=int(floor(code_hash(cell+vec2(5.0,floor(TIME*.42)))*16.0));
 vec2 f=fract(p);f.x+=.035*sin(TIME*1.5+cell.y*.7);
 return code_shape(f,sym)*pow(wave,2.1)*.43;
}
float ground_shimmer(vec2 pos){
 // Discrete short runs of tiny horizontal code on the level bank/field.
 vec2 p=pos/vec2(27.0,18.0);vec2 cell=floor(p);
 float cluster=code_hash(vec2(floor(cell.x/3.0),cell.y)+vec2(15.0,4.0));
 if(cluster>.30)return 0.0;
 float pulse=.5+.5*sin(TIME*1.0+cluster*18.0+cell.y*.6);
 int sym=int(floor(code_hash(cell+vec2(floor(TIME*.35),3.0))*16.0));
 return code_shape(fract(p),sym)*pow(pulse,2.5)*.24;
}
vec3 apply_art_code(vec3 color,vec2 uv,vec2 art_size){
 if(!code_enabled)return color;
 vec3 masks=texture(region_mask,clamp(uv,vec2(0.0),vec2(1.0))).rgb;
 vec2 pos=uv*art_size;
 float glyph=masks.r*rock_stream(pos)+masks.g*water_shimmer(pos)+masks.b*ground_shimmer(pos);
 float preserve_edges=1.0-.82*smoothstep(.22,.74,max(color.r,max(color.g,color.b)));
 return mix(color,code_ink,clamp(glyph*preserve_edges*code_intensity,0.0,.62));
}
