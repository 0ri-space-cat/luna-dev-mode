shader_type spatial;
render_mode unshaded, cull_back, depth_prepass_alpha, shadows_disabled, fog_disabled;
uniform bool clip_enabled=true;
uniform vec3 stop_point;
uniform vec3 start_point;
uniform vec3 forward_axis=vec3(1.,0.,0.);
uniform int style=1; // shared ElementArt clip/pool contract
uniform vec3 daylight_ambient=vec3(1.0);
uniform float opacity : hint_range(0.,1.)=1.;
varying vec3 world_p;
varying vec3 pigment;
void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	pigment=COLOR.rgb;
}
void fragment(){
	if(clip_enabled && (dot(world_p-stop_point,forward_axis)>.006 || dot(world_p-start_point,forward_axis)<-.012))discard;
	// Intentionally flat painted planes. The crystal hull's actual narrow
	// bevel polygons supply the pale edge facets, never a noisy texture.
	ALBEDO=pigment*mix(.95,1.05,smoothstep(-.40,.42,dot(normalize(NORMAL),normalize(vec3(-.25,.78,.50)))));
	ALBEDO*=daylight_ambient;
	ALPHA=opacity;
}
