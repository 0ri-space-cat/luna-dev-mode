shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;

// A bounded three-dimensional density/temperature field. A ray crosses the
// physical volume from its front face to back face; there is no image plane.
uniform float age=0.;
uniform float fade=1.;
uniform int visual_variant=0;
uniform int volume_kind=0;
uniform float span_scale=1.;
varying vec3 local_entry;
varying vec3 local_ray;
varying vec4 clip_entry;
varying vec4 clip_ray;

// Smooth trilinear value noise; unlike sprite frames the turbulence is
// continuous in all three spatial axes and time.
float hash31(vec3 p){
	p=fract(p*.1031);p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float noise3(vec3 p){
	vec3 i=floor(p);
	vec3 f=fract(p);f=f*f*(3.-2.*f);
	float a=hash31(i);
	float b=hash31(i+vec3(1.,0.,0.));
	float c=hash31(i+vec3(0.,1.,0.));
	float d=hash31(i+vec3(1.,1.,0.));
	float e=hash31(i+vec3(0.,0.,1.));
	float g=hash31(i+vec3(1.,0.,1.));
	float h=hash31(i+vec3(0.,1.,1.));
	float j=hash31(i+vec3(1.,1.,1.));
	return mix(mix(mix(a,b,f.x),mix(c,d,f.x),f.y),mix(mix(e,g,f.x),mix(h,j,f.x),f.y),f.z);
}
// Compact turbulent fireball. The envelope is almost spherical, with
// irregular rolling gas lobes rather than a comet tail or tentacles.
vec2 ball_gas(vec3 p){
 vec3 q=p*2.;
 float radius=length(q*vec3(1.,1.,1.04));
 float flow=age*7.;
 float coarse=noise3(q*3.0+vec3(flow*.6,-flow*.38,flow));
 float fine=noise3(q*7.7+vec3(-flow*.9,flow*.8,flow*1.1));
 float wobble=(coarse-.5)*.24+(fine-.5)*.14;
 float field=.89-radius+wobble;
 float shell=smoothstep(-.05,.14,field);
 float core=(1.-smoothstep(.10,.71,radius))*(.85+.22*fine);
 float density=clamp(shell*(.78+.25*fine)+core*.88,0.,1.8);
 float heat=clamp(.24+.54*(1.-smoothstep(.03,.93,radius))+.30*fine,0.,1.);
 return vec2(density,heat);
}
vec2 gas(vec3 p){
	if(volume_kind==1)return ball_gas(p);
	float z=p.z+.5;
	if(z<0. || z>1.)return vec2(0.);
	// Hot gas is injected at the star, breaks into successive uneven
	// turbulent packets, mixes and expands towards the far end. The
	// same density field evolves in three dimensions.
	float advected=z*span_scale-age*15.;
	float cone=smoothstep(.0,.34,z)*pow(max(.0001,1.-z),.22);
	vec3 coarse=vec3(p.xy*5.4,advected*.58);
	float warp_x=noise3(coarse+vec3(3.21,17.33,9.12));
	float warp_y=noise3(coarse+vec3(14.20,7.13,-4.21));
	vec2 sway=(vec2(warp_x,warp_y)-.5)*.24*cone;
	sway+=vec2(sin(advected*1.94+age*1.9),cos(advected*1.63-age*.7))*.023*cone;
	sway.y+=.13*z*z;
	vec2 xy=p.xy-sway;
	float pulse=.70+.45*noise3(vec3(2.5,9.1,advected*.86));
	float rad=max(.037,.405*cone*pulse);
	// Fine eddies have an independent advection rate. They make porous
	// wisp edges and patches inside the burning gas rather than a solid
	// uniformly occupied radial cross-section.
	vec3 q=vec3(xy*9.2,advected);
	float n0=noise3(q+vec3(0.,-age*.6,0.));
	float n1=noise3(vec3(xy*19.5,z*span_scale*2.15-age*27.)+vec3(13.71,-age*1.6,3.8));
	float n=.55*n0+.45*n1;
	float radial=length(xy/vec2(rad,rad*.87));
	float turbulence=(n-.51)*(visual_variant==0?1.48:1.75);
	float field=1.-radial+turbulence+.08*sin(z*23.-age*28.);
	float core=(1.-smoothstep(.10,.60,radial))*(.60+.40*n1);
	float burning_shell=smoothstep(-.16,.18,field)*smoothstep(.23,.72,n);
	// The core is narrow, the outer layer is broken hot gas; transparency
	// reveals gaps and detached turbulent eddies between pockets.
	float density=clamp(core*.72+burning_shell*.81,0.,1.);
	// A tiny dense hot ignition field starts at the real muzzle,
	// rather than a detached visual plume several pixels away from it.
	float source_radius=mix(.041,.122,smoothstep(.0,.22,z));
	float source_radial=length(xy/vec2(source_radius,source_radius*.84));
	float ignition=(1.-smoothstep(.12,.95,source_radial))*(1.-smoothstep(.13,.30,z));
	density=max(density,ignition*2.35);
	density*=smoothstep(.0,.004,z)*(1.-smoothstep(.80,1.,z));
	float heat=clamp(.13+.51*(1.-smoothstep(.07,.96,radial))+.33*n1+.12*(1.-z)+.23*ignition,0.,1.);
	return vec2(density,heat);
}
void vertex(){
	local_entry=VERTEX;
	// LUNA's camera is orthographic. All rays are parallel in world space;
	// converting that real camera direction to cone-local coordinates keeps
	// the apparent cross-section correct when the wand turns in 3D.
	vec3 world_ray=-INV_VIEW_MATRIX[2].xyz;
	local_ray=normalize((inverse(MODEL_MATRIX)*vec4(world_ray,0.)).xyz);
	clip_entry=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	clip_ray=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(local_ray,0.);
}
void fragment(){
	vec3 dir=normalize(local_ray);
	vec3 inv=1./(dir+sign(dir)*.00001+vec3(.0000001));
	vec3 t0=(-vec3(.5)-local_entry)*inv;
	vec3 t1=(vec3(.5)-local_entry)*inv;
	vec3 exits=max(t0,t1);
	float distance_to_back=max(.0,min(exits.x,min(exits.y,exits.z)));
	if(distance_to_back<.0001)discard;
	// Fixed budget and early cutoff bound the cost to the pixels actually
	// occupied by the volume. The enclosing box is never itself visible.
	const int STEPS=26;
	float step_size=distance_to_back/float(STEPS);
	float transmission=1.;
	float heat_sum=0.;
	float hottest=0.;
	float first=-1.;
	for(int i=0;i<STEPS;i++){
		float t=(float(i)+.5)*step_size;
		vec3 p=local_entry+dir*t;
		vec2 f=gas(p);
		float density=f.x;
		float opacity=1.-exp(-density*step_size*7.0);
		if(density>.075 && first<0.)first=t;
		float weight=transmission*opacity;
		heat_sum+=weight*f.y;
		hottest=max(hottest,f.y*smoothstep(.02,.55,density));
		transmission*=1.-opacity;
		if(transmission<.028)break;
	}
	float alpha=1.-transmission;
	float gas_alpha=alpha;
	// Thin anti-aliased contour follows the actual projected density
	// silhouette, with width measured in screen derivatives like ink.
	float edge_width=clamp(fwidth(gas_alpha)*.92,.013,.105);
	float ink=smoothstep(.098-edge_width,.098+edge_width*.18,gas_alpha)*
		(1.-smoothstep(.098+edge_width*.18,.098+edge_width*1.35,gas_alpha));
	if(alpha<.018 || first<0.)discard;
	float avg=heat_sum/max(alpha,.00001);
	float hot=.44*hottest+.56*avg;
	// Variant A: graphic warm bands with slightly soft drawn edges.
	// Variant B: broader, painted transitions with more semi-transparent
	// wisps breaking off the outer heated gas.
	vec3 red=vec3(.87,.094,.245);
	vec3 orange=vec3(1.,.32,.095);
	vec3 amber=vec3(1.,.655,.13);
	vec3 gold=vec3(1.,.87,.37);
	vec3 ivory=vec3(1.,.992,.81);
	vec3 color;
	if(visual_variant==0){
		color=mix(red,orange,smoothstep(.26,.49,alpha));
		color=mix(color,amber,smoothstep(.39,.49,hot)*smoothstep(.25,.55,alpha));
		color=mix(color,gold,smoothstep(.52,.61,hot)*smoothstep(.37,.68,alpha));
		color=mix(color,ivory,smoothstep(.66,.79,hot)*smoothstep(.65,.89,alpha));
		alpha=smoothstep(.040,.54,alpha)*.97;
	}else{
		color=mix(red,orange,smoothstep(.12,.48,alpha));
		color=mix(color,amber,smoothstep(.29,.57,hot)*smoothstep(.17,.55,alpha));
		color=mix(color,gold,smoothstep(.45,.75,hot)*smoothstep(.31,.77,alpha));
		color=mix(color,ivory,smoothstep(.63,.90,hot)*smoothstep(.55,.91,alpha));
		alpha=smoothstep(.02,.78,alpha)*.99;
	}
	// Luna's dark plum outline, warmed slightly by the hot red edge.
	// Only the thin density boundary gets ink; the turbulent interior
	// remains bright, unshaded living gas.
	vec3 outline=mix(vec3(.17,.088,.207),vec3(.34,.11,.09),.38);
	color=mix(color,outline,ink*.62);
	ALBEDO=color;
	ALPHA=max(alpha,ink*.57)*fade;
	// The first meaningful sample, not the transparent bounding face,
	// is used for depth testing against real geometry.
	vec4 clip_at=clip_entry+clip_ray*first;
	DEPTH=clamp((clip_at.z/clip_at.w-CLIP_SPACE_FAR)/(1.-CLIP_SPACE_FAR),0.,1.);
}
