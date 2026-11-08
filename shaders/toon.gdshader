shader_type spatial;
render_mode unshaded;
uniform vec4 color : source_color = vec4(0.34,0.10,0.20,1.0);
void fragment() { ALBEDO = color.rgb * (0.65 + 0.35 * step(0.0, NORMAL.y)); }
