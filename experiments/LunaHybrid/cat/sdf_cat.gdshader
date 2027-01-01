shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
#include "res://rendering/underlayer_actor_palette_3d.gdshaderinc"
#include "res://cat/sdf_cat_deform.gdshaderinc"
#include "res://rendering/toon_style_3d.gdshaderinc"
#include "res://rendering/wand_hack_feedback_3d.gdshaderinc"
#include "res://rendering/pink_rain_mix_3d.gdshaderinc"
uniform vec4 fur_from : source_color=vec4(.946,.505,.189,1.);
uniform vec4 fur_to : source_color=vec4(.946,.505,.189,1.);
uniform float recolor_strength=0.;
uniform float previous_strength=0.;
uniform float wave=1.;
uniform float burn_tint=0.;
uniform bool portrait_mask=false;
varying vec3 rest_p;
varying vec3 world_n;
float ellipsoid(vec3 p,vec3 c,vec3 r){ return length((p-c)/r)-1.0; }
float fill(float dist,float edge) { return 1.0-smoothstep(-edge,edge,dist); }
float oval(vec2 p,vec2 c,vec2 r){ return length((p-c)/r)-1.0; }
void vertex(){
    rest_p=VERTEX;
    VERTEX=cat_deform(rest_p);
    world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
    vec3 p=rest_p;
    vec3 cream=vec3(.973,.943,.862);
    vec3 ginger=vec3(.946,.505,.189);
    vec3 coal=vec3(.165,.194,.234);
    vec3 c=cream;
    // Three-dimensional, skin-locked pigment patches; no detachable
    // colored spheres, texture planes, transparency or global ink edges.
    float o=max(fill(ellipsoid(p,vec3(.24,.81,.26),vec3(.23,.31,.31)),.025),fill(ellipsoid(p,vec3(-.25,.48,-.20),vec3(.15,.18,.21)),.022));
    float dark=max(fill(ellipsoid(p,vec3(-.24,.81,.23),vec3(.228,.34,.30)),.025),fill(ellipsoid(p,vec3(.19,.49,-.29),vec3(.23,.235,.215)),.025));
    c=mix(c,ginger,o);c=mix(c,coal,dark);
    // Organic bands following the one continuous raised tail.
    float tail=(1.0-smoothstep(-.40,-.35,p.z))*smoothstep(.53,.69,p.y);
    float tband=smoothstep(.68,.70,p.y+(.045*sin(p.z*11.0)));
    vec3 tail_base=mix(cream,ginger,tband);tail_base=mix(tail_base,coal,smoothstep(.86,.884,p.y+.065*sin(p.x*11.0)));
    c=mix(c,tail_base,tail);
    // Only the ginger pigment is editable; vanilla fur and dark markings
    // remain the recognizable original calico pattern.
    float pigment=clamp(o*(1.0-dark)*(1.0-tail)+tail*tband*(1.0-smoothstep(.86,.884,p.y+.065*sin(p.x*11.0))),0.,1.);
    vec3 luma=vec3(.2126,.7152,.0722);
    vec3 from=clamp(fur_from.rgb/max(.05,dot(fur_from.rgb,luma))*dot(c,luma),vec3(0.),vec3(1.));
    vec3 to=clamp(fur_to.rgb/max(.05,dot(fur_to.rgb,luma))*dot(c,luma),vec3(0.),vec3(1.));
    float reveal=smoothstep(1.-wave*1.17,1.10-wave*1.17,clamp(p.y/1.05,0.,1.));
    c=mix(mix(c,from,pigment*previous_strength),mix(c,to,pigment*recolor_strength),reveal);
    // Two solid inner-ear markings, curved over the actual opaque skin.
    float ear_front=smoothstep(.265,.312,p.z)*smoothstep(.755,.818,p.y);
    float inner=fill(oval(vec2(abs(p.x),p.y),vec2(.237,.871),vec2(.053,.102)),.045)*ear_front;
    vec3 pink=mix(vec3(.92,.56,.47),vec3(.94,.69,.60),step(0.0,p.x));
    c=mix(c,pink,inner*.93);
    pigment*=1.0-inner*.93;
    // Features are surface pigment: never glued to an image/billboard.
    float face=smoothstep(.385,.428,p.z)*smoothstep(.33,.41,p.y)*(1.0-smoothstep(.74,.79,p.y));
    vec2 q=vec2(abs(p.x),p.y);
    float eye_y=.573;
    float aperture=max(.004,.069*(1.0-blink));
    vec2 eye_c=vec2(.143,eye_y);
    float eye=fill(oval(q,eye_c,vec2(.061,aperture)),.035)*face;
    vec3 pupil=vec3(.11,.13,.15);
    c=mix(c,pupil,eye);
    float iris=fill(oval(q,vec2(.143,eye_y-.006),vec2(.048,max(.002,(aperture-.009)))),.035)*eye;
    c=mix(c,vec3(.91,.699,.251),iris);
    float slit=fill(oval(q,vec2(.143,eye_y),vec2(.023,max(.002,aperture*.83))),.055)*iris;
    c=mix(c,pupil,slit);
    float shine=fill(oval(vec2(p.x,p.y),vec2(sign(p.x)*.143-.017,eye_y+.025*(1.0-blink)),vec2(.014,max(.001,.018*(1.0-blink)))),.09)*eye;
    c=mix(c,vec3(1.,.992,.96),shine);
    float nose=fill(oval(vec2(p.x,p.y),vec2(0.,.476),vec2(.026,.015)),.12)*face;
    c=mix(c,vec3(.43,.26,.27),nose);
    float mouth=fill(abs(p.y-(.438+.010*pow(abs(p.x)/.047,2.0)))-.004,.003)*step(abs(p.x),.048)*face;
    c=mix(c,vec3(.49,.35,.34),mouth);
    float blush=fill(oval(q,vec2(.192,.455),vec2(.03,.012)),.12)*face;
    c=mix(c,vec3(.98,.77,.71),blush*.62);
    // Same palette and lighting language as the approved fox and axolotl.
    vec3 n=normalize(world_n);
    float d=luna_toon_key(n);
    vec3 shaded=luna_toon_ramp(c,d,vec2(-.26,-.04),vec2(.50,.70),
      vec3(.71,.61,.76),vec3(.016,.006,.02),vec3(1.03,1.025,1.04),vec3(.008,.006,.01));
    vec3 ember=vec3(1.0,shaded.g*.46+.10,shaded.b*.49+.09);
    ALBEDO=mix(shaded,ember,clamp(burn_tint*pigment*.22,0.,.22));
    ALBEDO*=daylight_ambient;
    ALBEDO=luna_hack_wash(ALBEDO,FRAGCOORD.xy);
    ALBEDO=luna_rain_mix(ALBEDO,SCREEN_UV);
    ALBEDO=underlayer_fill(ALBEDO,NORMAL);
    if(portrait_mask){ALBEDO=vec3(pigment*(1.0-eye)*(1.0-nose),0.,0.);}
}
