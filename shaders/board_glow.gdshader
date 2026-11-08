shader_type canvas_item;
uniform vec4 accent : source_color = vec4(0.91,0.74,0.39,1.0);
void fragment() { COLOR = texture(TEXTURE,UV) * COLOR; }
