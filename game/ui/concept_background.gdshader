shader_type canvas_item;
render_mode unshaded;

// The prototype's radial-gradient(ellipse at 50% 0%, #2a2160, #121831 55%, #0b1020).
void fragment() {
	float distance = length((UV - vec2(0.5, 0.0)) / vec2(0.70710678, 1.41421356));
	vec3 top = vec3(0.164706, 0.129412, 0.376471);
	vec3 middle = vec3(0.070588, 0.094118, 0.192157);
	vec3 bottom = vec3(0.043137, 0.062745, 0.12549);
	vec3 color = distance < 0.55
		? mix(top, middle, distance / 0.55)
		: mix(middle, bottom, clamp((distance - 0.55) / 0.45, 0.0, 1.0));
	vec2 half_size = vec2(640.0, 360.0);
	vec2 q = abs(UV * half_size * 2.0 - half_size) - (half_size - vec2(8.0));
	float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 8.0;
	COLOR = vec4(color, 1.0 - smoothstep(-0.5, 0.5, edge));
}
