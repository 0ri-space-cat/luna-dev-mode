// Exact F6 continuous palette grade. Source art and geometry remain intact.
uniform float daylight_night : hint_range(0.0,1.0)=0.0;
uniform float daylight_warmth : hint_range(0.0,1.0)=0.0;
uniform vec3 daylight_ambient=vec3(1.0);
vec3 world_daylight_grade(vec3 base){
 float luma=dot(base,vec3(.25,.60,.15));
 vec3 warm=clamp(vec3(base.r*.72+luma*.43+.02,base.g*.76+luma*.15,base.b*.58+luma*.23),vec3(0.),vec3(1.));
 vec3 moon=clamp(vec3(base.r*.22+luma*.24,base.g*.48+luma*.38,base.b*.48+luma*.95),vec3(0.),vec3(1.));
 return mix(mix(base,warm,daylight_warmth),moon,daylight_night)*daylight_ambient;
}
