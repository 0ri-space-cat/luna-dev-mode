// Display-grade only. Original painted cels and alpha remain untouched.
// Color anchors come from the standing/walking palette and the actual new
// pose pixels. Position-independent because Luna is horizontal in two cels.
vec3 pose_match(vec3 raw, int species) {
    vec3 rgb = raw * 255.0;
    vec3 source[9];
    vec3 target[9];
    if (species == 1) {
        source = vec3[9](vec3(43,3,48),vec3(87,24,112),vec3(126,50,137),
            vec3(148,60,184),vec3(250,130,189),vec3(242,93,169),
            vec3(250,195,171),vec3(249,231,247),vec3(249,201,132));
        target = vec3[9](vec3(44,4,58),vec3(98,43,127),vec3(143,76,157),
            vec3(168,101,200),vec3(249,177,221),vec3(243,131,195),
            vec3(247,207,190),vec3(249,231,247),vec3(249,201,132));
    } else if (species == 2) {
        source = vec3[9](vec3(61,12,63),vec3(96,42,89),vec3(252,205,170),
            vec3(252,225,210),vec3(251,218,191),vec3(241,185,203),
            vec3(215,161,201),vec3(193,142,197),vec3(169,117,185));
        target = vec3[9](vec3(61,9,71),vec3(108,43,106),vec3(253,215,182),
            vec3(253,233,222),vec3(253,225,206),vec3(245,199,215),
            vec3(221,166,217),vec3(184,149,213),vec3(172,127,199));
    } else {
        source = vec3[9](vec3(48,7,41),vec3(90,51,32),vec3(165,134,69),
            vec3(214,202,116),vec3(178,169,99),vec3(249,189,105),
            vec3(251,221,179),vec3(244,207,156),vec3(139,109,71));
        target = vec3[9](vec3(47,11,45),vec3(89,51,31),vec3(166,143,74),
            vec3(203,199,120),vec3(183,177,109),vec3(244,188,101),
            vec3(251,228,180),vec3(245,201,135),vec3(140,118,84));
    }
    vec3 delta = vec3(0.0);
    float sum = 0.0;
    for (int i = 0; i < 9; i++) {
        vec3 diff = rgb-source[i];
        float w = 1.0 / (dot(diff,diff)+75.0);
        w *= w;
        sum += w;
        delta += (target[i]-source[i])*w;
    }
    return clamp((rgb + delta / max(sum,0.00000000001))/255.0,0.0,1.0);
}
