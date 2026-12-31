shader_type spatial;
render_mode unshaded,cull_disabled,depth_prepass_alpha,shadows_disabled,fog_disabled;

// Four clean bands. Filter the seams in screen space, independent of arc size.
void fragment(){
 float t=UV.x;
 float w=clamp(.65*fwidth(t),.006,.13);
 vec3 color=mix(vec3(1.,.345,.60),vec3(1.,.805,.13),smoothstep(.25-w,.25+w,t));
 color=mix(color,vec3(.39,.956,.405),smoothstep(.50-w,.50+w,t));
 color=mix(color,vec3(.135,.754,.974),smoothstep(.75-w,.75+w,t));
 ALBEDO=t>1.5 ? vec3(1.,.985,1.) : color;
 ALPHA=UV.y;
}
