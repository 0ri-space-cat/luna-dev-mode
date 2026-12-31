// The two original F6 visual languages are independent: a smooth moving
// spectrum at selection, and a brief pale cyan register-error on the real
// painted target. Zero visual state leaves the authored shader unchanged.
uniform float wand_glitch_wash : hint_range(0.0,1.0) = 0.0;
vec3 luna_hack_rainbow(vec2 screen,float clock) {
 float hue=fract((screen.y*.0085+screen.x*.0045)-clock*.56);
 vec3 wheel=clamp(abs(fract(hue+vec3(0.,2./3.,1./3.))*6.-3.)-1.,0.,1.);
 return mix(vec3(1.),wheel,.68);
}
vec3 luna_hack_wash(vec3 painted,vec2 screen) {
 if(wand_glitch_wash<=.001) return painted;
 // The approved 2D silhouette burst retained its exact form, briefly
 // changed toward icy white/cyan, and used a separate chromatic ghost.
 // The local mesh paint's luminance keeps the face and details readable.
 float lum=dot(painted,vec3(.299,.587,.114));
 vec3 light=mix(vec3(.36,.85,1.),vec3(.91,1.,1.),.43+.46*lum);
 float row=screen.y/2.5;
 float detail=1.-smoothstep(.22,.85,fwidth(row));
 light*=1.-(.5+.5*cos(row*6.2831853))*.055*detail;
 return mix(painted,light,wand_glitch_wash*.88);
}
