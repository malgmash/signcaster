shader_type canvas_item;
render_mode unshaded;

uniform vec2 card_size = vec2(200.0, 206.0);

float rounded_distance(vec2 position, vec2 half_size) {
	vec2 q = abs(position) - (half_size - vec2(16.0));
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 16.0;
}

void fragment() {
	vec2 position = UV * (card_size + vec2(120.0)) - vec2(60.0) - card_size * 0.5;
	float outside = smoothstep(0.0, 1.0, rounded_distance(position, card_size * 0.5));
	float shadow = max(rounded_distance(position - vec2(0.0, 12.0), card_size * 0.5), 0.0);
	float alpha = 0.35 * exp(-shadow * shadow / 450.0) * outside;
	COLOR = vec4(0.604, 0.651, 0.722, alpha);
}
