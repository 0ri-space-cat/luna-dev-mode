shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;
uniform float opacity : hint_range(0.0,1.0) = 1.0;
varying vec3 local_normal;
void vertex() {
 local_normal=NORMAL;
}
void fragment() {
 // Face is visible through a translucent blue-white crystalline envelope.
 // Large facet planes remain quiet; their rims make the volume legible.
 float edge=min(UV.x,min(UV.y,1.0-UV.x-UV.y));
 float rim=1.0-smoothstep(0.001,0.015,edge);
 float side=abs(normalize(local_normal).x);
 float top=max(0.0,normalize(local_normal).y);
 vec3 frost=mix(vec3(.30,.39,.86),vec3(.42,.91,1.0),COLOR.r);
 frost=mix(frost,vec3(.78,.97,1.0),top*.70);
 ALBEDO=mix(frost,vec3(.93,.99,1.0),rim*.76);
 ALPHA=(.31+side*.22+top*.17+rim*.26)*opacity;
}
