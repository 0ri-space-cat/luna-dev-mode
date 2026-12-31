shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;
uniform float water_time = 0.0;
uniform float presence : hint_range(0.0,1.0) = 1.0;
uniform float density : hint_range(0.0,1.0) = .2;
uniform bool current = false;
varying vec3 local_p;
void vertex() {
 local_p=VERTEX;
 if (current) {
  float wave=sin(VERTEX.z*43.0-water_time*19.0);
  VERTEX.xy*=1.0+.12*wave+.045*sin(VERTEX.z*81.0-water_time*32.0);
 }
}
void fragment() {
 float facing=max(0.0,dot(normalize(NORMAL),normalize(-VERTEX)));
 float outer=1.0-smoothstep(.03,.20,facing);
 float rim=1.0-smoothstep(.18,.48,facing);
 vec3 cyan=current?vec3(.12,.64,.94):vec3(.20,.72,.92);
 vec3 dark=vec3(.10,.43,.65);
 vec3 pale=vec3(.75,.96,1.0);
 float foil=smoothstep(.55,.75,NORMAL.y) * smoothstep(.08,.38,NORMAL.x);
 float glint=smoothstep(.76,.87,dot(normalize(NORMAL),normalize(vec3(-.50,.65,.52))));
 float phase=local_p.z*51.0-water_time*26.0 + 1.7*sin(local_p.y*3.0+local_p.z*10.0);
 float ribbon=smoothstep(.63,.91,sin(phase))*smoothstep(-.55,.6,local_p.y);
 vec3 base=mix(cyan,pale,glint*.92+foil*.24);
 if(current) base=mix(base,pale,ribbon*.46);
 ALBEDO=mix(mix(base,vec3(.51,.91,.99),rim),dark,outer*.92);
 ALPHA=clamp(density+rim*.43+outer*.36+glint*.63+(current?ribbon*.21:0.0),0.0,.97)*presence;
}
