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
