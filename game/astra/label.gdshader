shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform float code;
void fragment(){ALBEDO=vec3(code/12.,0.,0.);}
