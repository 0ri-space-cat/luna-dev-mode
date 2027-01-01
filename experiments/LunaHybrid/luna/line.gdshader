shader_type spatial;
uniform float outline_scale : hint_range(0.5,1.0) = 0.75;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
#include "res://rendering/underlayer_actor_palette_3d.gdshaderinc"
uniform float stroke = 1.0;
uniform float sleeve_detail : hint_range(0.0,1.0) = 1.0;
uniform float join_detail : hint_range(0.0,1.0) = 1.0;
varying float stroke_width;
#include "res://rendering/portal_clip_3d.gdshaderinc"
#include "res://rendering/toon_style_3d.gdshaderinc"
#include "res://rendering/wand_hack_feedback_3d.gdshaderinc"
void vertex(){
	portal_world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vec4 pos = MODELVIEW_MATRIX * vec4(VERTEX,1.);
	float pixels_per_m = luna_toon_pixels_per_metre(VIEWPORT_SIZE.y,PROJECTION_MATRIX[1][1]);
	float pixels = luna_toon_ink_px(pixels_per_m,.020,1.85,3.4);
 pixels = underlayer_width(pixels * outline_scale);
	float inner = max(0.0,UV2.y) * sleeve_detail;
	float detail = max(0.0,-UV2.y);
	float pom = step(2.5,detail)*(1.-step(4.,detail))*join_detail;
	float strong=step(4.,detail)*(1.-step(5.,detail))*join_detail;
	float band=step(5.,detail)*join_detail;
	float mask=detail;
	if(detail>=5.) {mask=detail-5.;}
	else if(detail>=4.) {mask=detail-4.;}
	else if(detail>=3.) {mask=detail-3.;}
	float join = min(mask,1.0)*join_detail;
	stroke_width=max(UV.x,join*mix(mix(.72,1.02,strong),.64,band));
	pos.xy += n.xy * (pixels / pixels_per_m) * stroke_width * stroke * mix(1.0,.95,inner);
	// Larger depth offset keeps intersection seams behind the painted forms.
	float depth_offset = mix(.052+.025*(1.-UV.x), .012+.012*(1.-UV.x), UV2.x);
	// The sleeve/corpus join needs slightly nearer ink to remain visible
	// when its own expanded hull sits against the hoodie. Other ink is
	// byte-for-byte unchanged, including face and hair.
	pos.z -= mix(mix(mix(depth_offset,-.028,inner),mix(mix(-.023,-.038,strong),.001,band),join),.006,pom);
	// Include the extruded ink's screen coordinate in the same cut.
	portal_world_pos=(INV_VIEW_MATRIX*pos).xyz;
	if(portal_clipping && portal_floor_arc) pos.z+=portal_depth_bias;
	POSITION = PROJECTION_MATRIX*pos;
}
void fragment(){
	if(portal_clipping && beyond_portal_rim(portal_world_pos,normalize(INV_VIEW_MATRIX[2].xyz))) discard;
	if(stroke_width<.025){discard;}
	vec3 ink = mix(vec3(.17,.088,.207),vec3(.245,.128,.255),UV2.x*.62);
	ALBEDO = mix(mix(ink,vec3(.26,.143,.29),max(0.0,UV2.y)*sleeve_detail*.25),vec3(.19,.095,.23),clamp(-UV2.y,0.0,1.0)*join_detail*.65);

 ALBEDO*=daylight_ambient;
 ALBEDO=underlayer_line(ALBEDO);
}
