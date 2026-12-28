shader_type canvas_item;
render_mode unshaded;

uniform vec2 panel_size = vec2(440.0, 100.0);
uniform bool glyph = false;
uniform bool diagonal = false;
uniform vec4 first : source_color = vec4(0.231, 0.878, 0.541, 1.0);
uniform vec4 middle : source_color = vec4(1.0, 0.827, 0.302, 1.0);
uniform vec4 last : source_color = vec4(0.753, 0.482, 1.0, 1.0);
uniform float radius = 16.0;
varying vec2 local_position;

void vertex() { local_position = VERTEX; }

void fragment() {
	vec2 uv = local_position / panel_size;
	float phase = clamp(diagonal ? (uv.x + uv.y) * 0.5 : uv.x, 0.0, 1.0);
	vec4 shade = phase < 0.5 ? mix(first, middle, phase * 2.0) : mix(middle, last, phase * 2.0 - 1.0);
	float alpha;
	if (glyph) { alpha = texture(TEXTURE, UV).a * COLOR.a; }
	else {
		vec2 q = abs(local_position - panel_size * 0.5) - (panel_size * 0.5 - vec2(radius));
		float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
		alpha = 1.0 - smoothstep(-0.5, 0.5, edge);
	}
	vec3 output_color = glyph && length(COLOR.rgb) < 0.1 ? COLOR.rgb : shade.rgb;
	COLOR = vec4(output_color, shade.a * alpha);
}
