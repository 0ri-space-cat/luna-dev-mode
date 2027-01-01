shader_type canvas_item;
render_mode unshaded;
uniform sampler2D world_screen:hint_screen_texture,filter_linear,repeat_disable;
float neon(vec3 c){return smoothstep(.32,.68,c.g)*smoothstep(.24,.57,c.b)*smoothstep(.06,.27,c.g-c.r);}
void fragment(){
 vec2 uv=SCREEN_UV,px=SCREEN_PIXEL_SIZE;
 vec3 base=texture(world_screen,uv).rgb;
 float halo=0.0;
 for(int i=0;i<8;i++){
  float a=float(i)*.785398;
  vec2 d=vec2(cos(a),sin(a))*px;
  halo+=neon(texture(world_screen,uv+d*2.7).rgb)*.085;
  halo+=neon(texture(world_screen,uv+d*1.35).rgb)*.040;
 }
 // Same small soft bloom on the real actor ink and the painted neon,
 // below all HUD/effect canvases. No global scene-grade or normal mode.
 vec3 bloom=vec3(.018,.14,.18)*halo*(1.0-neon(base)*.78);
 COLOR=vec4(clamp(base+bloom,vec3(0.),vec3(1.)),1.0);
}
