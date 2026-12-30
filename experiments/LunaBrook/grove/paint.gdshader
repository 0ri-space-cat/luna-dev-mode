shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
varying vec3 tint;
void vertex(){tint=COLOR.rgb;}
void fragment(){ALBEDO=tint;}
