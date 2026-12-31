// Shared author-approved light direction, cel shading and daylight contract.
// Masks, fabric/paint recoloring, burn tint and per-material tone ranges
// remain at the call site. Do not normalize an already normalized vector.
uniform vec3 daylight_ambient=vec3(1.0);
float luna_toon_key(vec3 normal_world_unit) {
 return dot(normal_world_unit,normalize(vec3(-.52,.78,.43)));
}
vec3 luna_toon_ramp(vec3 paint,float d,vec2 shadow_band,vec2 sun_band,
 vec3 shadow_mul,vec3 shadow_add,vec3 sun_mul,vec3 sun_add) {
 float half_light=smoothstep(shadow_band.x,shadow_band.y,d);
 float sunlight=smoothstep(sun_band.x,sun_band.y,d);
 vec3 shaded=mix(paint*shadow_mul+shadow_add,paint,half_light);
 return mix(shaded,paint*sun_mul+sun_add,sunlight);
}
float luna_toon_pixels_per_metre(float viewport_height,float projection_y) {
 return .5 * viewport_height * abs(projection_y);
}

// Orthographic ink. Limit coverage in screen pixels, independent of model
// size. Callers keep their authored detail masks, palette and depth offsets.
float luna_toon_ink_px(float pixels_per_m, float metres, float low, float high) {
 return clamp(pixels_per_m * metres, low, high);
}
