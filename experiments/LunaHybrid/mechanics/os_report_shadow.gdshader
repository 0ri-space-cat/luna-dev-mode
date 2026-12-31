shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform sampler2D ink : filter_linear, repeat_disable;
uniform vec2 pixel = vec2(0.00078125, 0.00138889);
uniform float softness = 1.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.43;
// A diffuse, transparent Gaussian shadow, not outlines or chromatic split.
// The physical quad sits behind the native Label3D text but in front of
// the authored plate. Standard depth test clips it behind real entities.
void fragment() {
	vec2 sample_at=UV-vec2(0.0, 2.0)*pixel*softness;
	float a=0.0;
	for(int y=-2;y<=2;y++) {
		float wy=y==0?6.0:(abs(y)==1?4.0:1.0);
		for(int x=-2;x<=2;x++) {
			float wx=x==0?6.0:(abs(x)==1?4.0:1.0);
			vec2 delta=vec2(float(x),float(y))*pixel*2.35*softness;
			a+=texture(ink,sample_at+delta).a*wx*wy;
		}
	}
	ALBEDO=vec3(0.17,0.12,0.24);
	ALPHA=a/256.0*opacity;
}
