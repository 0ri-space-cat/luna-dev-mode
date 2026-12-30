shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform vec3 fur:source_color=vec3(1.,.859,.659);
varying vec3 tint;
void vertex(){tint=COLOR.rgb;}
void fragment(){
 vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
 if(n.z<0.)n=-n;
 float k=dot(n,normalize(vec3(-.57,.79,.38)));
 vec3 c=tint;
 if(distance(c,vec3(1.,.859,.659))<.015)c=fur;
 c*=mix(vec3(.79,.735,.865),vec3(.955,.93,.97),smoothstep(-.32,-.17,k));
 c*=mix(vec3(1.),vec3(1.055,1.06,1.03),smoothstep(.21,.32,k));
 ALBEDO=c;
}
