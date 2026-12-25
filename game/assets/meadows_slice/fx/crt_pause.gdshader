shader_type canvas_item;
render_mode unshaded;
uniform sampler2D world_screen : hint_screen_texture, repeat_disable, filter_linear;
// Draw above the frozen world, below selection and HUD; drive elapsed independently of world time.
uniform float elapsed = 0.0;
// Recoloring retains its established softer backdrop; the TV signal is for code editing.
uniform bool hacking = true;
uniform float strength : hint_range(0.0,1.0) = 1.0;
uniform float sweep_seconds : hint_range(0.5,4.0) = 1.82;
// Stable grain within each small block and discrete noise frames. No full-screen flashes.
float signal_noise(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
void fragment() {
	vec2 uv = SCREEN_UV;
	// A single rolling TV scan acquires the frozen picture from top to bottom.
	// Keep the original world visible ahead of the scan. Only the presentation
	// is delayed: the simulation is paused immediately by the editor.
	float duration = hacking ? 0.66 : sweep_seconds;
	float t = clamp(elapsed / duration, 0.0, 1.0);
	float center = mix(-0.16, 1.16, t);
	float offset = (uv.y - center) * 29.0;
	float band = exp(-offset * offset) * (1.0 - step(duration, elapsed));
	float acquired = hacking ? 1.0 - smoothstep(center - 0.085, center + 0.085, uv.y) : 1.0;
	float y = uv.y / SCREEN_PIXEL_SIZE.y;
	float shift = band * (sin(y * 1.55 + elapsed * 25.0) * 5.0 + sin(y * 0.38 + elapsed * 14.0) * 4.0);
	float px = SCREEN_PIXEL_SIZE.x * strength * (hacking ? 0.68 : 1.0);
    float frame = floor(elapsed * 14.0);
    float row = floor(y / 2.0);
    float phase = fract(elapsed / 5.3);
    float roll_dist = (uv.y - mix(-0.12, 1.12, phase)) * 55.0;
    float roll = exp(-roll_dist * roll_dist);
    float dropout = step(0.82, signal_noise(vec2(row, frame)));
    // A passing horizontal sync break briefly shifts a few scan rows, not the entire picture.
    float tear = hacking ? roll * (signal_noise(vec2(row + 51.0, frame)) - 0.5) * 9.0 * strength : 0.0;
    vec2 sample_uv = uv + vec2(tear * SCREEN_PIXEL_SIZE.x, 0.0);
	// A rapidly varying horizontal offset must not select an unpopulated mip level.
	vec3 scene = vec3(textureLod(world_screen, sample_uv + vec2(px * (shift - band * 3.0),0),0.0).r,
	                 textureLod(world_screen, sample_uv + vec2(px * shift,0),0.0).g,
	                 textureLod(world_screen, sample_uv + vec2(px * (shift + band * 3.0),0),0.0).b);
	float stripes = (0.5 + 0.5 * sin(y * 1.256637)) * 0.055;
	scene = scene * (1.0 + strength * (vec3(0.02,0.043,0.095) + stripes)) + strength * (vec3(0.008,0.020,0.047) + band * vec3(0.025,0.04,0.06));
	if (hacking) {
        // A light frozen-screen wash stays visible after the initial scan.
        // Soft ice-blue wash marks the pause clearly; keep the noise level unchanged.
        vec2 pixel = uv / SCREEN_PIXEL_SIZE;
        float grit = signal_noise(vec2(floor(pixel.x / 2.0) + frame * 29.0, row)) - 0.5;
        float scan = 0.5 + 0.5 * sin(pixel.y * 1.570796);
        // Low-amplitude, narrow horizontal interference drifts slowly over the still scene.
        float line = roll * (0.25 + 0.75 * dropout);
        scene = mix(scene, vec3(0.68, 0.88, 1.0), strength * 0.34);
        scene += strength * (grit * 0.054 - scan * 0.042 + line * 0.092);
    }
    // Local cyan sync edge (not a full-screen flash). The approved static
	// grade and interference are unchanged once the wave has crossed.
	vec3 raw = textureLod(world_screen, uv, 0.0).rgb;
	float edge = hacking ? band * 0.055 * strength : 0.0;
	vec3 result = mix(raw, scene, acquired) + vec3(0.45, 0.8, 1.0) * edge;
	COLOR = vec4(clamp(result, 0.0, 1.0), 1.0);
}
