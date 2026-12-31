shader_type spatial;
render_mode unshaded,cull_front,shadows_disabled,fog_disabled;
#include "res://rendering/toon_style_3d.gdshaderinc"
void vertex(){
	vec4 pos=MODELVIEW_MATRIX*vec4(VERTEX,1.);
	vec3 n=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
	float px=luna_toon_pixels_per_metre(VIEWPORT_SIZE.y,PROJECTION_MATRIX[1][1]);
	float stroke=luna_toon_ink_px(px,.022,1.75,3.6)*UV.x;
	pos.xy+=n.xy*stroke/px;
	pos.z-=(.045+.02*(1.-UV.x));
	POSITION=PROJECTION_MATRIX*pos;
}
void fragment(){
	if(UV.x<.025)discard;
	ALBEDO=mix(vec3(.12,.071,.18),vec3(.031,.16,.19),UV.y);
}
