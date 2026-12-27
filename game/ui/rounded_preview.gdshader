shader_type canvas_item;
render_mode unshaded;

uniform vec2 panel_size = vec2(340.0, 330.0);
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

void fragment() {
	vec2 half_size = panel_size * 0.5;
	vec2 q = abs(UV * panel_size - half_size) - (half_size - vec2(22.0));
	float distance = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 22.0;
	float mask = UV.y < 0.5 ? 1.0 - smoothstep(-0.5, 0.5, distance) : 1.0;
	COLOR = texture(TEXTURE, UV) * vertex_tint;
	COLOR.a *= mask;
}
