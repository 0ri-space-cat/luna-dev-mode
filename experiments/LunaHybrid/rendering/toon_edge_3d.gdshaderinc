// Fragment-only. Keep the artist's transition when resolved. When it
// shrinks below one pixel, filter the final field, not the wrapped angle.
float luna_toon_edge(float low, float high, float value) {
 float mid = (low + high) * .5;
 float half_width = max((high - low) * .5, .60 * fwidth(value));
 return smoothstep(mid - half_width, mid + half_width, value);
}
