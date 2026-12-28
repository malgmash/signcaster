shader_type canvas_item;
render_mode unshaded;

uniform vec2 panel_size = vec2(200.0, 206.0);

void fragment() {
	vec2 half_size = panel_size * 0.5;
	vec2 q = abs(UV * panel_size - half_size) - (half_size - vec2(16.0));
	float distance = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 16.0;
	vec4 top = vec4(0.604, 0.651, 0.722, 0.22);
	vec4 bottom = vec4(0.039216, 0.062745, 0.12549, 0.86);
	COLOR = mix(top, bottom, clamp(UV.y / 0.55, 0.0, 1.0));
	COLOR.a *= 1.0 - smoothstep(-0.5, 0.5, distance);
}
