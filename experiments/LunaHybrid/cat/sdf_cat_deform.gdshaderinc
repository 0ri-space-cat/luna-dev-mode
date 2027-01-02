uniform float kitten = 0.0;
uniform float gait_phase = 0.0;
uniform float gait_amount : hint_range(0.0,1.0) = 0.0;
uniform float idle_time = 0.0;
uniform float blink : hint_range(0.0,1.0) = 0.0;

// One deformation for paint, dark stroke, and effect passes.
vec3 cat_deform(vec3 rest_pos){
    vec3 pos=rest_pos;
    float a=gait_amount;
    float breathing=sin(idle_time*2.7)*0.013;
    float body=smoothstep(.15,.43,pos.y);
    pos.x*=1.0+breathing*body;
    pos.y+=body*(breathing*.35+a*.018*(1.0-cos(2.0*gait_phase)));
    // Deformation is continuous on a single watertight mesh. Paw lift is
    // only in the swing interval; standing feet remain planted.
    float front=step(-.075,rest_pos.z);
    float side=step(0.0,rest_pos.x);
    float phase=gait_phase+(front==side?0.0:3.14159265);
    float leg=(1.0-smoothstep(.06,.32,rest_pos.y))*smoothstep(.07,.17,abs(rest_pos.x));
    pos.z+=leg*a*.118*cos(phase);
    pos.y+=leg*a*.112*max(0.0,sin(phase));
    float tail=(1.0-smoothstep(-.67,-.45,rest_pos.z))*smoothstep(.35,.76,rest_pos.y);
    pos.x+=tail*(.105*sin(idle_time*4.2-rest_pos.y*2.1)+a*.035*sin(gait_phase));
    pos.z+=tail*.023*cos(idle_time*3.4);
    float head=smoothstep(.21,.47,rest_pos.z)*smoothstep(.43,.68,rest_pos.y);
    pos.y+=head*.006*sin(idle_time*2.9+.3);
    // A continuous second set of proportions. The skull widens below
    // the eyes, feet stay planted, the rump and tail tuck towards the neck.
    if (kitten>0.0) {
        vec3 r=rest_pos;
        float skull=smoothstep(.00,.26,r.z)*smoothstep(.18,.45,r.y);
        float cheek=1.0-smoothstep(.48,.79,r.y);
        float paw=1.0-smoothstep(.075,.21,r.y);
        float ear=smoothstep(.75,1.04,r.y)*skull;
        float tuft=smoothstep(.48,.87,r.y)*(1.0-smoothstep(-.51,-.36,r.z));
        vec3 small=pos;
        small.x*=1.0+(.23+.13*cheek)*skull+.09*paw;
        small.x+=sign(r.x)*ear*.018;
        small.y-=.088*smoothstep(.025,.34,r.y);
        small.y+=(r.y-.53)*.19*skull-.079*ear;
        small.z+=.20*max(.0,.20-r.z)-.075*skull;
        small.z-=.38*max(.0,r.z-.49)*skull;
        small.y-=tuft*.15;
        small.x+=tuft*(.105+.065*sin(idle_time*6.4));
        small.y+=body*a*.034*(1.0-cos(2.0*gait_phase));
        small.x+=skull*.012*sin(idle_time*3.1);
        pos=mix(pos,small,kitten);
    }
    return pos;
}
