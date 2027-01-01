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
    return pos;
}
