shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;
uniform float water_time = 0.0;
uniform float presence : hint_range(0.0,1.0) = 1.0;
uniform float fill_alpha : hint_range(0.0,1.0) = .12;
uniform vec3 fill_tint = vec3(.55,.91,1.);
void fragment() {
 // The locked orthographic camera sees a true circle. The projected
 // sphere normal supplies the circle coordinates, not a billboard.
 vec2 p=normalize(NORMAL).xy;
 float r=length(p);
 float line= smoothstep(.902,.925,r);
 float outer=smoothstep(.979,.994,r);
 float white_rim=smoothstep(.904,.924,r)*(1.0-smoothstep(.949,.968,r));
 float angle=atan(p.y,p.x);
 float arc_length=smoothstep(1.69,1.84,angle)*(1.0-smoothstep(2.78,2.95,angle));
 float arc_radius=.735;
 float arc_width=.049*sqrt(max(.02,arc_length))+.015;
 float crescent=(1.0-smoothstep(arc_width-.012,arc_width+.009,abs(r-arc_radius)))*arc_length;
 // Two deliberately simple hand-drawn highlights: a curved brush
 // stroke and a short dot. No soft specular blob or glass reflection.
 float dot_a=1.0-smoothstep(.052,.073,length((p-vec2(-.73,.14))*vec2(1.,.86)));
 float accent=(1.0-smoothstep(.031,.052,abs(r-.78)))*smoothstep(-1.11,-.97,angle)*(1.0-smoothstep(-.40,-.28,angle));
 vec3 fill=fill_tint;
 vec3 cyan=vec3(.13,.75,.93);
 vec3 rim_white=vec3(.88,.99,1.);
 vec3 dark_cyan=vec3(.17,.61,.80);
 vec3 color=mix(fill,cyan,line);
 color=mix(color,rim_white,white_rim*.97);
 color=mix(color,dark_cyan,outer);
 float highlight=max(crescent,dot_a);
 color=mix(color,vec3(1.,1.,.99),highlight);
 color=mix(color,rim_white,accent*.78);
 ALBEDO=color;
 ALPHA=max(max(fill_alpha,line*.95),max(highlight*.98,accent*.68))*presence;
}
