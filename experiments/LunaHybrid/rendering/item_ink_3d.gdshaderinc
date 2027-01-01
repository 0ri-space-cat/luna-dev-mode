// Common screen-space outline for authored physical tools and collectibles.
// A single primary stroke; subordinate details are lighter, not another style.
// Preserve the mesh's faceted paint normals, but expand welded normals when
// available, so coincident face vertices cannot open cracks in the ink hull.
uniform float ink_weight : hint_range(0.0,1.0) = 1.0;
uniform vec3 ink_extent = vec3(.1);
uniform bool ink_welded_normal = false;
vec3 luna_item_ink_normal(vec3 fallback_normal,vec2 encoded) {
 if (!ink_welded_normal) return fallback_normal;
 vec3 n=vec3(encoded,1.-abs(encoded.x)-abs(encoded.y));
 if(n.z<0.) {
  vec2 signs=vec2(n.x>=0.?1.:-1.,n.y>=0.?1.:-1.);
  n.xy=(vec2(1.)-abs(n.yx))*signs;
 }
 return normalize(n);
}
vec3 luna_item_ink_position(vec3 vertex,vec3 normal,vec2 encoded,mat4 modelview,mat3 normal_matrix,float ppm,float viewport_height) {
 vec3 pos=(modelview*vec4(vertex,1.)).xyz;
 vec3 n=normalize(normal_matrix*luna_item_ink_normal(normal,encoded));
 // A detail cannot consume its own visible silhouette at tiny/hacked sizes.
 // Measure its real projected geometric extent, independent of author scale.
 vec2 extent_x=(modelview*vec4(ink_extent.x,0.,0.,0.)).xy;
 vec2 extent_y=(modelview*vec4(0.,ink_extent.y,0.,0.)).xy;
 vec2 extent_z=(modelview*vec4(0.,0.,ink_extent.z,0.)).xy;
 float extent_px=max(length(extent_x),max(length(extent_y),length(extent_z)))*ppm;
 float screen_scale=clamp(viewport_height/720.,.80,2.);
 float authored=mix(.30,1.18,ink_weight)*screen_scale;
 float pixels=min(authored,max(.12,extent_px*.16));
 // At a welded corner use its projected bisector; avoid full-normalizing
 // front-facing vertices. This keeps the shell continuous without faceting.
 pos.xy+=n.xy/max(.70,length(n.xy))*pixels/ppm;
 // All shell fragments stay behind the authored painted surface; a world-
 // space normal offset at a hard corner previously produced dark pinholes.
 pos.z-=max(.00025,pixels/ppm*.18);
 return pos;
}
const vec3 LUNA_ITEM_INK_RGB=vec3(.17,.088,.207);
