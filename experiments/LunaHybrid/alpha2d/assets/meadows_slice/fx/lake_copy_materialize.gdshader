shader_type canvas_item;
render_mode unshaded, blend_mix;
uniform float progress : hint_range(0.0,1.0) = 0.0;
void fragment() {
  vec4 art=texture(TEXTURE,UV);
  float fade=(1.0-smoothstep(0.08,1.0,progress));
  // Only the copied silhouette, not its original palette or its collision.
  float sweep=1.0-smoothstep(.0,.48,abs(UV.y-(1.0-progress)));
  float opacity=art.a*fade*(.22+.24*sweep);
  COLOR = vec4(.50,.88,1.0,opacity);
}
