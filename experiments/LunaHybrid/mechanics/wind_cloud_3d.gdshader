shader_type spatial;
render_mode unshaded,cull_back,depth_draw_never,shadows_disabled,fog_disabled;
uniform vec3 start_point;
uniform vec3 stop_point;
uniform vec3 forward_axis=vec3(1.,0.,0.);
uniform int style=3;
uniform vec4 cloud_tint:source_color=vec4(.74,1.,.96,.28);
uniform bool soft_tail=true;
varying vec3 world_p;
varying vec3 local_p;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;local_p=VERTEX;}
void fragment(){
 float span=max(.005,dot(stop_point-start_point,forward_axis));
 float along=dot(world_p-start_point,forward_axis);
 if(along<-.004||along>span+.004)discard;
 // A long gradual opacity envelope before the physical ray stop. No visible
 // flat end cap at a collider or at the normal maximum throw distance.
 float edge=min(.35,span*.29);
 float clip_fade=smoothstep(0.,edge*.46,along)*(1.-smoothstep(span-edge,span,along));
 float facing=abs(dot(normalize(NORMAL),normalize(VIEW)));
 // Soft rounded surface alpha; the diffuse edge falls to zero rather than
 // the crisp rim of a plastic sphere. All particles have real 3D geometry.
 float vapor=pow(smoothstep(.035,.87,facing),1.2);
 float light=dot(normalize(NORMAL),normalize(vec3(-.34,.83,.44)));
 float tone=smoothstep(-.40,.75,light);
 float softness=.91+.09*sin(local_p.x*5.2+local_p.y*3.1)*cos(local_p.z*3.4-local_p.y*2.7);
 vec3 pigment=mix(cloud_tint.rgb*vec3(.78,.93,.97), mix(cloud_tint.rgb,vec3(.95,1.,.99),.29),tone);
 ALBEDO=clamp(pigment,vec3(0.),vec3(1.));
 ALPHA=clamp(cloud_tint.a*vapor*softness*(soft_tail ? clip_fade : 1.),0.,1.);
}
