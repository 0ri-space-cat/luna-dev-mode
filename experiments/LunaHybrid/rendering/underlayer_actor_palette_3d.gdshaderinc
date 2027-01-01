// A single Lake-inspired palette for every real world creature. Normal paint,
// rig, portal clipping, pigment and physical ownership stay unchanged.
uniform bool underlayer_enabled=false;
const vec3 underlayer_ink=vec3(.14,.80,.91);
const vec3 underlayer_dark=vec3(.012,.077,.139);
float underlayer_width(float original){return underlayer_enabled?3.15:original;}
vec3 underlayer_fill(vec3 source,vec3 view_normal){
 if(!underlayer_enabled)return source;
 float l=dot(source,vec3(.299,.587,.114));
 float drawing=smoothstep(.035,.25,fwidth(l));
 float silhouette=pow(1.0-abs(normalize(view_normal).z),4.0);
 // Dark drawn marks (eyes, mouth, glasses, shell and clothing joins)
 // become subdued cyan ink even when they are separate small meshes.
 float dark_mark=1.0-smoothstep(.13,.30,l);
 float light_panel=smoothstep(.38,.95,l);
 vec3 fill=underlayer_dark+vec3(.018,.065,.09)*light_panel+vec3(.018,.155,.20)*dark_mark;
 return fill+vec3(.04,.31,.36)*drawing+vec3(.022,.14,.17)*silhouette;
}
vec3 underlayer_line(vec3 source){return underlayer_enabled?underlayer_ink:source;}
