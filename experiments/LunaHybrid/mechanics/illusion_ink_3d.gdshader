shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform float stroke = 1.0;
uniform float sleeve_detail : hint_range(0.0,1.0) = 1.0;
uniform float join_detail : hint_range(0.0,1.0) = 1.0;
varying float stroke_width;
uniform bool portal_clipping = false;
uniform vec3 portal_plane_origin;
uniform vec3 portal_plane_normal;
uniform bool portal_floor_arc = false;
uniform vec3 portal_axis_x;
uniform vec3 portal_axis_y;
uniform vec2 portal_radii;
uniform float portal_depth_bias = 0.0;
varying vec3 portal_world_pos;
// Perspective of the real aperture: intersect the camera ray with the
// floor plane, then clip against the FRONT INNER ELLIPSE arc, not its
// horizontal centerline. The ink and painted surface use identical math.
bool beyond_portal_rim(vec3 world_pos, vec3 toward_camera) {
	float h=dot(world_pos-portal_plane_origin,portal_plane_normal);
	if(!portal_floor_arc) return h<0.;
	float normal_component=dot(toward_camera,portal_plane_normal);
	if(abs(normal_component)<.001) return h<0.;
	vec3 point=world_pos-toward_camera*h/normal_component-portal_plane_origin;
	vec2 uv=vec2(dot(point,portal_axis_x),dot(point,portal_axis_y))/portal_radii;
	vec2 front=normalize(vec2(dot(toward_camera,portal_axis_x),dot(toward_camera,portal_axis_y))/portal_radii);
	vec2 side=vec2(-front.y,front.x);
	float lateral=dot(uv,side);
	// The colored lower rim begins at .83. Outside the horizontal
	// aperture, its tangent stays at the center height.
	float arc=sqrt(max(0.,.83*.83-lateral*lateral));
	return dot(uv,front)>arc;
}
void vertex(){
	portal_world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vec4 pos = MODELVIEW_MATRIX * vec4(VERTEX,1.);
	float pixels_per_m = .5 * VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]);
	float pixels = clamp(pixels_per_m * .020,1.85,3.4);
	float inner = max(0.0,UV2.y) * sleeve_detail;
	float detail = max(0.0,-UV2.y);
	float pom = step(2.5,detail)*(1.-step(4.,detail))*join_detail;
	float strong=step(4.,detail)*(1.-step(5.,detail))*join_detail;
	float band=step(5.,detail)*join_detail;
	float mask=detail;
	if(detail>=5.) {mask=detail-5.;}
	else if(detail>=4.) {mask=detail-4.;}
	else if(detail>=3.) {mask=detail-3.;}
	float join = min(mask,1.0)*join_detail;
	stroke_width=max(UV.x,join*mix(mix(.72,1.02,strong),.64,band));
	pos.xy += n.xy * (pixels / pixels_per_m) * stroke_width * stroke * mix(1.0,.95,inner);
	// Larger depth offset keeps intersection seams behind the painted forms.
	float depth_offset = mix(.052+.025*(1.-UV.x), .012+.012*(1.-UV.x), UV2.x);
	// The sleeve/corpus join needs slightly nearer ink to remain visible
	// when its own expanded hull sits against the hoodie. Other ink is
	// byte-for-byte unchanged, including face and hair.
	pos.z -= mix(mix(mix(depth_offset,-.028,inner),mix(mix(-.023,-.038,strong),.001,band),join),.006,pom);
	// Include the extruded ink's screen coordinate in the same cut.
	portal_world_pos=(INV_VIEW_MATRIX*pos).xyz;
	if(portal_clipping && portal_floor_arc) pos.z+=portal_depth_bias;
	POSITION = PROJECTION_MATRIX*pos;
}
uniform float opacity=1.;
void fragment(){
	if(portal_clipping && beyond_portal_rim(portal_world_pos,normalize(INV_VIEW_MATRIX[2].xyz))) discard;
	if(stroke_width<.025){discard;}
	vec3 ink = mix(vec3(.17,.088,.207),vec3(.245,.128,.255),UV2.x*.62);
	ALBEDO = mix(mix(ink,vec3(.26,.143,.29),max(0.0,UV2.y)*sleeve_detail*.25),vec3(.19,.095,.23),clamp(-UV2.y,0.0,1.0)*join_detail*.65);

	ALBEDO=mix(ALBEDO,vec3(.67,.76,1.),.24);
	ALPHA=.62*opacity;
}
