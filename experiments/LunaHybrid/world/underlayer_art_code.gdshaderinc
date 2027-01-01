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
// A single low-contrast, evenly distributed field, not isolated patches.
// A continuous artwork mask only modulates direction, never cuts the code off.
float unified_code(vec2 pos,float down){
 vec2 p=pos/vec2(34.0,28.0);
 float col=floor(p.x),seed=code_hash(vec2(col,3.8));
 p.y-=down*(TIME*(.78+seed*.37)+seed*4.0);
 vec2 cell=floor(p),f=fract(p);
 float noise=code_hash(cell+vec2(11.0,5.0));
 float pulse=.60+.40*sin(TIME*.87+noise*6.28+cell.y*.31);
 int sym=int(floor(code_hash(cell+vec2(5.0,floor(TIME*.27)))*16.0));
 float glyph=code_shape(f,sym);
 return glyph*(.18+.28*pulse)*(1.0-.52*smoothstep(.72,1.0,noise));
}
float level_grid(vec2 pos){
 // The painted meadow has its own shallow perspective despite the fixed
 // orthographic gameplay camera. The distant rows compress, foreground
 // cells expand and depth lines converge toward the painted horizon.
 // Anchored to source-space coordinates: camera zoom/pan cannot slide it.
 float depth=max(200.0,pos.y+390.0);
 vec2 tile=vec2((pos.x-650.0)/(depth*.065),31000.0/depth);
 vec2 line=abs(fract(tile+.5)-.5);
 vec2 aa=max(fwidth(tile),vec2(.0001));
 vec2 g=1.0-smoothstep(aa*.16,aa*1.14,line);
 float distance_fade=mix(.47,1.0,smoothstep(130.0,590.0,pos.y));
 return max(g.x,g.y)*distance_fade;
}
vec3 lake_palette(vec3 color){
 // Match the Lake's deep-blue darks and restrained turquoise highlights;
 // preserve the composition and the actual drawn boundaries exactly.
 float peak=max(color.r,max(color.g,color.b));
 float dark=1.0-smoothstep(.10,.43,peak);
 vec3 c=color+vec3(.012,.065,.092)*dark;
 float hi=smoothstep(.20,.90,peak);
 c=mix(c,c*vec3(.88,.82,.95),hi*.72);
 return c;
}
vec3 apply_art_code(vec3 color,vec2 uv,vec2 pos,bool grass){
 vec3 masks=texture(region_mask,clamp(uv,vec2(0.0),vec2(1.0))).rgb;
 float peak=max(color.r,max(color.g,color.b));
 float preserve_edges=1.0-.86*smoothstep(.22,.74,peak);
 // The outline and underlying paint are preserved; the square mesh only
 // appears on grass; its color and thinness follow the Lake's geometry lines.
 if(grass)color=mix(color,vec3(.10,.39,.50),level_grid(pos)*smoothstep(.15,.92,masks.b)*.20*preserve_edges);
 if(!code_enabled)return color;
 float flow=clamp(masks.r*.92,0.0,1.0);
 float glyph=unified_code(pos,flow);
 float scan=.5+.5*sin(pos.y*.52-TIME*.55);
 float film=.012+.012*scan;
 return mix(color,code_ink,clamp((glyph*.23+film)*preserve_edges*code_intensity,0.0,.22));
}
