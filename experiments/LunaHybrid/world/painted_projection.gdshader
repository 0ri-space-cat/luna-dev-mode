shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D plate : source_color, filter_linear, repeat_disable;
uniform sampler2D reserve : source_color, filter_linear, repeat_disable;
#include "res://world/daylight_palette_3d.gdshaderinc"
#include "res://world/local_glow_3d.gdshaderinc"
void fragment(){
	vec2 p=UV*vec2(1280.0,720.0);
	vec2 edge=min(p,vec2(1280.0,720.0)-p);
	// The artist's extended plate is clean for 24 pixels inboard. Feather
	// only the outer strip; the complete playable painting stays intact.
	float weight=smoothstep(0.0,17.0,min(edge.x,edge.y));
	vec2 reserve_uv=(p-vec2(-112.0,-152.0))/vec2(1504.0,912.0);
	ALBEDO=mix(texture(reserve,reserve_uv).rgb,texture(plate,UV).rgb,weight);

 ALBEDO=local_glow_meadow(world_daylight_grade(ALBEDO),ALBEDO,p);
}
