shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
uniform bool use_vertex_ink = true;
uniform vec3 daylight_ambient=vec3(1.);
varying vec3 pigment;
varying vec3 normal_world;
void vertex(){
 pigment=COLOR.rgb;
 normal_world=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
 vec3 n=normalize(normal_world);
 float light=dot(n,normalize(vec3(-.48,.78,.40)));
 vec3 dark=pigment*vec3(.39,.55,.81)+vec3(.045,.018,.088);
 vec3 middle=pigment*.91+vec3(.012,.036,.023);
 vec3 bright=pigment*1.15+vec3(.112,.090,.025);
 vec3 paint=mix(dark,middle,smoothstep(-.30,-.10,light));
 paint=mix(paint,bright,smoothstep(.44,.62,light));
 // Fine self-edge ink at the cylinder's contour and crossing vines.
 // Real shading follows the volume, never a texture pasted onto a ribbon.
 float edge=1.-smoothstep(.035,.16,abs(normalize(NORMAL).z));
 ALBEDO=mix(paint,vec3(.072,.144,.205),edge*.76)*daylight_ambient;
}
