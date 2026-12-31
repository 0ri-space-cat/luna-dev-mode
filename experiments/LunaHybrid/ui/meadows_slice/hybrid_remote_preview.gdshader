shader_type canvas_item;
render_mode unshaded;
uniform sampler2D pigment_mask:filter_linear,repeat_disable;
uniform vec4 pigment:source_color=vec4(1.);
uniform bool enabled=false;
void fragment(){
 vec4 original=texture(TEXTURE,UV);
 float coverage=texture(pigment_mask,UV).r;
 vec3 luma=vec3(.2126,.7152,.0722);
 vec3 chroma=pigment.rgb/max(.05,dot(pigment.rgb,luma));
 vec3 replacement=clamp(chroma*dot(original.rgb,luma),vec3(0.),vec3(1.));
 COLOR=vec4(mix(original.rgb,replacement,enabled?coverage:0.),original.a);
}
