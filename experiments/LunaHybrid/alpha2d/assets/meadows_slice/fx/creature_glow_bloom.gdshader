shader_type canvas_item;
render_mode unshaded, blend_add;
#include "res://alpha2d/assets/meadows_slice/characters/fox/motion_uv.gdshaderinc"

// Light scattered from the actual animated alpha silhouette. The cached
// distance field gives continuous smooth diffusion, not an offset-copy blur.
uniform sampler2D pose : filter_linear, repeat_disable;
uniform sampler2D distance_field : filter_linear, repeat_disable;
uniform vec4 field_rect = vec4(0.0,0.0,1.0,1.0);
uniform vec2 field_source_size = vec2(128.0);
uniform float distance_limit = 128.0;
uniform vec4 local_rect;
uniform vec4 texture_rect = vec4(0.0,0.0,1.0,1.0);
uniform vec2 mirror_axes = vec2(0.0);
uniform vec4 ink : source_color = vec4(1.0);
uniform float stroke_width_px = 24.0;
uniform float edge_softness = 0.28;
uniform bool fox_motion = false;
uniform vec3 motion = vec3(0.0);
varying vec2 local_pos;
void vertex() { local_pos = VERTEX; }

void fragment() {
	vec2 p=(local_pos-local_rect.xy)/local_rect.zw;
	p=mix(p,1.0-p,mirror_axes);
	float density=max(length(dFdx(p)*field_source_size),length(dFdy(p)*field_source_size));
	vec2 warped=p;
	if (fox_motion) warped=meadow_fox_motion_uv(p,motion.x,motion.y,motion.z);
	float center=0.0;
	if (min(p.x,p.y)>=0.0 && max(p.x,p.y)<=1.0) {
		center=texture(pose,texture_rect.xy+clamp(warped,vec2(0.0),vec2(1.0))*texture_rect.zw).a;
	}
	vec2 field_uv=field_rect.xy+warped*field_rect.zw;
	float light=0.0;
	if (min(field_uv.x,field_uv.y)>=0.0 && max(field_uv.x,field_uv.y)<=1.0 && center<.995) {
		float distance_px=texture(distance_field,field_uv).r*distance_limit/max(density,.001);
		float t=distance_px/max(stroke_width_px,1.0);
		float shoulder=exp(-8.0*t*t);
		float scatter=exp(-2.8*t*t)*(1.0-smoothstep(.73,1.0,t));
		light=(.44*shoulder+.56*scatter)*(1.0-center);
	}
	vec3 color=mix(vec3(1.0,.56,.19),vec3(1.0,.90,.56),light);
	COLOR=vec4(color,light*ink.a);
}
