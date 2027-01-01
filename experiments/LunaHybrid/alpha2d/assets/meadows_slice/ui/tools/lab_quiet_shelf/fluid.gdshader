shader_type canvas_item;
uniform vec4 liquid : source_color = vec4(.91,.67,.82,1.0);
uniform float level = 191.;
uniform float wave_amp = 0.;
uniform float phase = 0.;
uniform float bubble_lift = 0.;
uniform bool filled = false;
varying vec4 vertex_color;
void vertex(){vertex_color=COLOR;}
void fragment() {
    vec4 body=texture(TEXTURE,UV);
    float x=UV.x*180.;
    float y=UV.y*216.;
    float surface=level+sin(phase+x/38.)*wave_amp;
    float wet=filled?smoothstep(-.55,.55,y-surface):0.;
    vec3 out_color=mix(body.rgb,liquid.rgb,wet);
    float rim=filled?(1.-smoothstep(.65,1.7,abs(y-surface)))*.93:0.;
    out_color=mix(out_color,vec3(1.,.96,.98),rim);
    vec2 p=vec2(x,y+bubble_lift);
    float bubbles=0.;
    bubbles=max(bubbles,1.-smoothstep(.55,1.35,abs(length(p-vec2(60.,163.))-3.7)));
    bubbles=max(bubbles,1.-smoothstep(.55,1.35,abs(length(p-vec2(104.,140.))-2.1)));
    bubbles=max(bubbles,1.-smoothstep(.55,1.35,abs(length(p-vec2(123.,163.))-2.8)));
    bubbles=max(bubbles,1.-smoothstep(.55,1.35,abs(length(p-vec2(85.,179.))-4.3)));
    out_color=mix(out_color,vec3(1.,.97,.99),bubbles*wet*.10);
    COLOR=vec4(out_color,body.a)*vertex_color;
}
