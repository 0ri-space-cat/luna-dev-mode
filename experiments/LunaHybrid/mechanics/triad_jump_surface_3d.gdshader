shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled, depth_prepass_alpha;
uniform int kind = 13;
uniform vec4 tint : source_color = vec4(1.0);
uniform float presence : hint_range(0.0,1.0) = 1.0;
uniform float water_density = .76;
uniform bool water_column=false;
uniform float flow_phase=0.;
varying vec3 local_p;
uniform vec3 daylight_ambient=vec3(1.);
varying vec3 world_normal;
varying vec3 pigment;
void vertex() {
 local_p=VERTEX;
 world_normal=MODEL_NORMAL_MATRIX*NORMAL;
 pigment=COLOR.rgb;
}
void fragment() {
 float face=abs(dot(normalize(NORMAL),normalize(VIEW)));
 float d=dot(normalize(world_normal),normalize(vec3(-.52,.78,.43)));
 vec3 base=pigment*tint.rgb;
 if(kind==14){
  float rim=1.0-smoothstep(.055,.25,face);
  float glint=smoothstep(.80,.91,dot(normalize(NORMAL),normalize(vec3(-.58,.65,.49))));
  vec3 water=mix(base,vec3(.85,.98,1.0),glint*.82);
  if (water_column) {
   float angle=atan(local_p.z,local_p.x);
   float streak=smoothstep(.72,.93,sin(angle*2.9+local_p.y*3.7-flow_phase*2.2));
   float band=smoothstep(.7,.95,sin(local_p.y*15.-flow_phase*7.+angle*.75));
   float pale_edge=(1.-smoothstep(.10,.24,face))*smoothstep(.01,.06,face);
   water=mix(vec3(.26,.41,.83),vec3(.24,.91,.98),smoothstep(-.22,.13,d));
   water=mix(water,vec3(.86,.99,1.),streak*.83+band*.10);
   water=mix(water,vec3(.90,.99,1.),pale_edge*.9);
   rim=1.-smoothstep(.012,.055,face);
  }
  ALBEDO=mix(water,vec3(.16,.37,.77),rim*.82)*daylight_ambient;
  ALPHA=clamp(water_density+rim*.23+glint*.25,0.,.98)*presence;
 }else if(kind==16){
  ALBEDO=base*mix(.83,1.08,smoothstep(-.4,.65,d))*daylight_ambient;
  ALPHA=presence*smoothstep(.04,.68,face);
 }else{
  vec3 shade=mix(base*vec3(.79,.58,.77),base,smoothstep(-.30,-.03,d));
  shade=mix(shade,base*1.10,smoothstep(.49,.77,d));
  vec3 edge=kind==13?vec3(.36,.14,.23):vec3(.06,.27,.25);
  ALBEDO=mix(edge,shade,smoothstep(.025,.25,face))*daylight_ambient;
  ALPHA=presence;
 }
}
