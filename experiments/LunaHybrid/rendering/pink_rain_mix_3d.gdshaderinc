// The same bottom-to-top print, flat ink hold and bottom-to-top reveal
// as F6 pink_rain_mix. Rows are in the live model's screen projection,
// not UV islands: ears, eyes, tail, fur and original ink fill together.
uniform bool rain_inking=false;
uniform vec4 rain_ink : source_color=vec4(1.,.44,.76,1.);
uniform vec2 rain_rows=vec2(1.1,1.1);
uniform float rain_edge=.003;
vec3 luna_rain_mix(vec3 painted,vec2 screen_uv) {
 if(!rain_inking)return painted;
 float edge=max(.00001,rain_edge);
 float active=smoothstep(rain_rows.x-edge,rain_rows.x,screen_uv.y)
    *(1.0-smoothstep(rain_rows.y,rain_rows.y+edge,screen_uv.y));
 return mix(painted,rain_ink.rgb,active);
}
