shader_type canvas_item;
render_mode unshaded;
varying vec2 world_point;
void vertex(){ world_point=VERTEX; }
float grid(vec2 p,float spacing){
	vec2 q=p/spacing;
	vec2 edge=abs(fract(q+0.5)-0.5);
	vec2 aa=max(fwidth(q),vec2(.0001));
	vec2 line=1.0-smoothstep(aa*.20,aa*1.15,edge);
	return max(line.x,line.y);
}
void fragment(){
	// A single coherent oblique lattice, anchored to the actual collision plane.
	vec2 axes=vec2(world_point.x+world_point.y*.50,world_point.y-world_point.x*.32);
	float minor=grid(axes,52.0);
	float major=grid(axes,208.0);
	COLOR=vec4(vec3(.015,.065,.144)+vec3(.018,.12,.20)*minor*.54+vec3(.012,.065,.10)*major*.48,1.0);
}
