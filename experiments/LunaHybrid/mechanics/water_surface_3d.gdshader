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
  float angle=atan(VERTEX.y,VERTEX.x);
  float phase=VERTEX.z*37.0-water_time*19.0;
  float wave=sin(phase);
  VERTEX.xy*=1.0+.044*wave+.024*sin(phase*1.63+angle*2.0);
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
 if (current) {
  // A cylindrical fluid cross-section reads through its lighter visible
  // upper surface and curved, moving water crests. These contours are
  // evaluated on the solid 3D surface, not a screen-facing rectangle.
  float angular=atan(local_p.y,local_p.x);
  // Broken longitudinal highlights, with a gentle direction change
  // as water travels. Gate each narrow angular streak independently
  // so they cannot become regularly wrapped candy-cane rings.
  float z=local_p.z;
  float path=angular*3.0+.63*sin(z*8.0-water_time*4.0)+z*1.7;
  float segment=smoothstep(-.25,.25,sin(z*18.0-water_time*13.0+angular*2.7));
  float crest=smoothstep(.86,.95,sin(path))*segment;
  float second=smoothstep(.92,.98,sin(angular*4.0+z*2.4+.40*sin(z*11.0-water_time*3.0)))*smoothstep(.0,.45,sin(z*13.0-water_time*11.0-angular*1.8));
  float top=smoothstep(-.16,.16,NORMAL.y);
  float sky=smoothstep(.50,.73,NORMAL.y);
  vec3 axis_ink=mix(vec3(.11,.61,.85),vec3(.31,.81,.97),top);
  axis_ink=mix(axis_ink,vec3(.57,.91,1.),sky*.7);
  vec3 surface=mix(axis_ink,vec3(.84,.98,1.),crest*(.55+.33*top));
  surface=mix(surface,vec3(.93,.99,1.),second*.48*top);
  float inner_line=(1.0-smoothstep(.12,.36,facing))*smoothstep(.015,.065,facing);
  float far_edge=1.0-smoothstep(.005,.05,facing);
  surface=mix(surface,vec3(.77,.97,1.),inner_line*.93);
  surface=mix(surface,vec3(.15,.55,.76),far_edge*.7);
  ALBEDO=surface;
  ALPHA=clamp(density+inner_line*.19+crest*.12,0.,.98)*presence;
 } else {
 vec3 base=mix(cyan,pale,glint*.92+foil*.24);
 if(current) base=mix(base,pale,ribbon*.46);
 ALBEDO=mix(mix(base,vec3(.51,.91,.99),rim),dark,outer*.92);
 ALPHA=clamp(density+rim*.43+outer*.36+glint*.63+(current?ribbon*.21:0.0),0.0,.97)*presence;
 }
}
