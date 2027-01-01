shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,blend_mix;
uniform vec4 code_color:source_color=vec4(.26,.86,1.0,1.0);
uniform float intensity:hint_range(0.0,1.0)=.52;
varying vec3 world_pos;
varying vec3 world_normal;
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
int glyph_mask(int g){
 if(g==0)return 1022367;if(g==1)return 935012;if(g==2)return 988807;if(g==3)return 493191;
 if(g==4)return 561049;if(g==5)return 493343;if(g==6)return 431902;if(g==7)return 140431;
 if(g==8)return 431766;if(g==9)return 495254;if(g==10)return 28512;if(g==11)return 616041;
 if(g==12)return 61680;if(g==13)return 70216;if(g==14)return 270628;return 149570;
}
void fragment(){
 vec3 n=abs(normalize(world_normal));
 // Actual surface projection: horizontal surfaces flow along Z; vertical
 // rock facets flow down their respective local world plane. Not screen text.
 vec2 plane=n.y>=max(n.x,n.z)?world_pos.xz:(n.x>n.z?vec2(world_pos.z,-world_pos.y):vec2(world_pos.x,-world_pos.y));
 vec2 p=plane*vec2(5.5,4.15);
 float col=floor(p.x);
 float seed=hash2(vec2(col,3.8));
 float shift=TIME*(1.55+seed*1.1)+seed*31.0;
 p.y-=shift;
 vec2 cell=floor(p);
 float lane=hash2(vec2(col,12.3));
 if(lane>.61)discard;
 float trail=mod(cell.y+19.0*seed,17.0);
 if(trail>7.5)discard;
 vec2 f=(fract(p)-.5)*1.42+.5;
 if(f.x<0.0||f.x>=1.0||f.y<0.0||f.y>=1.0)discard;
 ivec2 px=ivec2(floor(f*vec2(4.0,5.0)));
 int symbol=int(floor(hash2(cell+vec2(floor(TIME*.72),0.0))*16.0));
 int bit=px.x+px.y*4;
 if(((glyph_mask(symbol)>>bit)&1)==0)discard;
 float light=1.0-smoothstep(0.0,7.5,trail);
 ALBEDO=code_color.rgb;
 ALPHA=(.12+.55*light)*intensity;
}
