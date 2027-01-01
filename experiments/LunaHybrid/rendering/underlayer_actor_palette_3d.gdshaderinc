// A single Lake-inspired palette for every real world creature. Normal paint,
// rig, portal clipping, pigment and physical ownership stay unchanged.
uniform bool underlayer_enabled=false;
const vec3 underlayer_ink=vec3(.12,.79,.91);
const vec3 underlayer_dark=vec3(.012,.077,.139);
float underlayer_width(float original){return underlayer_enabled?2.15:original;}
vec3 underlayer_fill(vec3 source,vec3 view_normal){
 if(!underlayer_enabled)return source;
 float l=dot(source,vec3(.299,.587,.114));
 float drawing=smoothstep(.055,.34,fwidth(l));
 float silhouette=pow(1.0-abs(normalize(view_normal).z),4.0);
 vec3 fill=underlayer_dark+vec3(.012,.045,.062)*l;
 return fill+vec3(.035,.22,.28)*drawing+vec3(.018,.105,.127)*silhouette;
}
vec3 underlayer_line(vec3 source){return underlayer_enabled?underlayer_ink:source;}
