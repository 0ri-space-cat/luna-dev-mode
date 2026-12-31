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
 vec3 dark=pigment*vec3(.54,.65,.49);
 vec3 middle=pigment*.86+vec3(.025,.037,.006);
 vec3 bright=pigment*1.14+vec3(.055,.080,.012);
 vec3 paint=mix(dark,middle,smoothstep(-.30,-.10,light));
 paint=mix(paint,bright,smoothstep(.35,.52,light));
 // Fine self-edge ink at the cylinder's contour and crossing vines.
 // Real shading follows the volume, never a texture pasted onto a ribbon.
 float edge=1.-smoothstep(.055,.21,abs(normalize(NORMAL).z));
 ALBEDO=mix(paint,vec3(.10,.19,.075),edge*.76)*daylight_ambient;
}
