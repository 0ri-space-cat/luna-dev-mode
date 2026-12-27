// The current potion/food color is a separate lease. Never overwrites
// authored palettes, permanent remote swatches, alpha or lighting.
uniform bool temporary_pigment_enabled = false;
uniform bool temporary_pigment_vivid = false;
uniform float temporary_pigment_hue : hint_range(0.0,1.0) = 0.0;
vec3 temporary_pigment(vec3 rgb) {
	if (!temporary_pigment_enabled) { return rgb; }
	float chroma = max(rgb.r,max(rgb.g,rgb.b))-min(rgb.r,min(rgb.g,rgb.b));
	float luma = dot(rgb,vec3(.299,.587,.114));
	float gate = smoothstep(.035,.18,chroma)*smoothstep(.13,.33,luma)*(1.0-smoothstep(.88,.99,luma));
	vec3 hue = clamp(abs(fract(vec3(temporary_pigment_hue)+vec3(0.,2./3.,1./3.))*6.-3.)-1.,0.,1.);
	vec3 delta=(hue-vec3(dot(hue,vec3(.299,.587,.114))))*chroma*(temporary_pigment_vivid ? 1.48 : 1.0);
	float pos=max(.001,max(delta.r,max(delta.g,delta.b)));
	float neg=max(.001,-min(delta.r,min(delta.g,delta.b)));
	float fit=min(1.,min((1.-luma)/pos,luma/neg));
	return mix(rgb,vec3(luma)+delta*fit,gate*(temporary_pigment_vivid ? .98 : .9));
}
vec3 temporary_hero_pigment(vec3 rgb) {
	float skin=smoothstep(.025,.07,rgb.r-rgb.g)*smoothstep(.025,.08,rgb.g-rgb.b)*smoothstep(.52,.71,rgb.r);
	return mix(temporary_pigment(rgb),rgb,skin);
}
