shader_type canvas_item;
render_mode unshaded;

uniform int world = 0;
uniform bool moving = true;
uniform float elapsed = 0.0;
uniform vec2 panel_size = vec2(1280.0, 720.0);
uniform float corner_radius = 0.0;
uniform sampler2D trees_back : filter_linear_mipmap, repeat_enable;
uniform sampler2D trees_front : filter_linear_mipmap, repeat_enable;
uniform sampler2D forest : filter_linear_mipmap;

vec3 layer(vec3 base, vec4 top) { return mix(base, top.rgb, top.a); }

float disk(vec2 point, vec2 center, float radius) {
	return 1.0 - smoothstep(radius - 0.7, radius + 0.7, distance(point, center));
}

vec3 stadium(vec2 uv, vec2 pixels, float t) {
	vec3 color = mix(vec3(0.027, 0.063, 0.153), vec3(0.059, 0.122, 0.271), clamp(uv.y / 0.45, 0.0, 1.0));
	if (uv.y > 0.38 && uv.y < 0.65) {
		color = mix(vec3(0.09, 0.141, 0.29), vec3(0.051, 0.086, 0.192), (uv.y - 0.38) / 0.27);
		vec2 crowd = pixels - vec2(0.0, panel_size.y * 0.38);
		float dots = disk(mod(crowd + vec2(t * 221.0 / 9.0, 0.0), vec2(13.0, 11.0)), vec2(6.5, 5.5), 1.4);
		color = mix(color, vec3(1.0), dots * 0.3);
		dots = disk(mod(crowd + vec2(t * 221.0 / 9.0 - 6.0, -5.0), vec2(13.0, 11.0)), vec2(6.5, 5.5), 1.4);
		color = mix(color, vec3(0.231, 0.878, 0.541), dots * 0.28);
		dots = disk(mod(crowd + vec2(t * 221.0 / 9.0 - 3.0, -8.0), vec2(17.0, 13.0)), vec2(8.5, 6.5), 1.4);
		color = mix(color, vec3(0.431, 0.627, 1.0), dots * 0.25);
	}
	if (uv.y > 0.64 && uv.y < 0.675) {
		float stripe = moving ? step(156.0, mod(pixels.x + t * 50.0, 160.0)) : step(0.5, uv.x);
		color = mix(vec3(0.122, 0.541, 0.298), moving ? vec3(0.059, 0.31, 0.169) : vec3(0.141, 0.325, 0.788), stripe);
	}
	if (uv.y >= 0.675) {
		float spacing = moving ? 160.0 : panel_size.x * 0.0935;
		float stripe = mod(pixels.x + pixels.y * 0.249 + t * 160.0 / 1.3, spacing);
		color = mix(vec3(0.114, 0.478, 0.227), vec3(0.102, 0.439, 0.208), step(spacing * 0.5, stripe));
		color = mix(color, vec3(1.0), (1.0 - smoothstep(2.0, 4.0, stripe)) * 0.34);
	}
	for (int i = 0; i < 5; i++) {
		float x = moving ? mod(float(i) * 320.0 + 100.0 - t * 1280.0 / 48.0 + 320.0, 1600.0) - 320.0 : (0.08 + float(i) * 0.30) * panel_size.x;
		if (!moving && i > 2) { continue; }
		vec2 lamp_size = vec2(moving ? 115.0 : panel_size.x * 0.09, panel_size.y * 0.06);
		vec2 lamp = vec2(x, panel_size.y * 0.06);
		vec2 center = lamp + lamp_size * 0.5;
		float pulse = moving ? 0.5 - 0.5 * cos((t + float(i) * 0.8) * 6.283185 / 3.2) : 0.65;
		vec2 glow = (pixels - center) / vec2(lamp_size.x * 0.85, lamp_size.y * 2.0);
		color += vec3(1.0, 0.98, 0.824) * exp(-dot(glow, glow)) * mix(0.12, 0.4, pulse);
		vec2 beam = (pixels - vec2(center.x, lamp.y)) / vec2(panel_size.x * 0.18, panel_size.y * 0.55);
		color += vec3(1.0, 0.98, 0.824) * exp(-dot(beam, beam) * 3.0) * mix(0.035, 0.15, pulse);
		vec2 p = pixels - lamp;
		if (p.y > lamp_size.y && p.y < lamp_size.y * 4.8 && abs(p.x - lamp_size.x * 0.5) < lamp_size.x * 0.05) { color = vec3(0.102, 0.141, 0.259); }
		if (p.x > 0.0 && p.x < lamp_size.x && p.y > 0.0 && p.y < lamp_size.y) {
			color = mix(vec3(1.0, 0.984, 0.878), vec3(0.741, 0.714, 0.549), step(0.75, fract(p.x / (lamp_size.x * 0.16))));
			color *= mix(0.7, 1.15, pulse);
		}
	}
	return color;
}

vec3 woods(vec2 uv, vec2 pixels, float t) {
	vec3 color = mix(vec3(0.09, 0.043, 0.227), vec3(0.165, 0.078, 0.388), clamp(uv.y / 0.38, 0.0, 1.0));
	color = mix(color, vec3(0.106, 0.184, 0.369), clamp((uv.y - 0.38) / 0.30, 0.0, 1.0));
	vec2 moon = vec2(panel_size.x * 0.84, panel_size.y * 0.08 + panel_size.x * 0.04);
	float radius = panel_size.x * 0.04;
	float distance_to_moon = distance(pixels, moon);
	color += vec3(1.0, 0.941, 0.706) * exp(-pow(distance_to_moon / (radius + 45.0), 2.0) * 2.0) * 0.3;
	float moon_shade = clamp(distance(pixels, moon - vec2(radius * 0.3)) / (radius * 2.0), 0.0, 1.0);
	color = mix(color, mix(vec3(1.0, 0.984, 0.91), vec3(0.851, 0.761, 0.478), moon_shade), disk(pixels, moon, radius));
	if (uv.y > 0.12 && uv.y < 0.74) {
		vec2 tree_uv = vec2(uv.x, (uv.y - 0.12) / 0.62);
		tree_uv.y = clamp(tree_uv.y, 0.004, 0.996);
		if (moving) {
			color = layer(color, texture(trees_back, tree_uv + vec2(t / 70.0, 0.0)));
			color = layer(color, texture(trees_front, tree_uv + vec2(t / 30.0, 0.0)));
		} else {
			color = layer(color, texture(forest, tree_uv));
		}
	}
	if (uv.y > 0.73) {
		color = mix(vec3(0.106, 0.29, 0.275), vec3(0.051, 0.141, 0.141), (uv.y - 0.73) / 0.27);
		if (moving) {
			vec2 floor_position = pixels - vec2(0.0, panel_size.y * 0.73);
			float speck = disk(mod(floor_position + vec2(t * 120.0, -10.0), vec2(90.0, 36.0)), vec2(45.0, 18.0), 2.0);
			color = mix(color, vec3(0.624, 0.969, 0.902), speck * 0.35);
		}
	}
	for (int i = 0; i < 16; i++) {
		float seed = float(i);
		vec2 anchor = vec2(fract(sin(seed * 127.1 + 1.0) * 43758.5453), 0.2 + fract(sin(seed * 51.7 + 4.0) * 32718.2) * 0.65) * panel_size;
		float drift = 0.5 - 0.5 * cos(elapsed * 0.9 + seed * 2.7);
		vec2 position = anchor + vec2(18.0, -24.0) * drift;
		float d = distance(position, pixels);
		color += vec3(1.0, 0.965, 0.659) * (exp(-d * d / 80.0) * 0.35 + disk(pixels, position, 3.0)) * mix(0.3, 1.0, drift);
	}
	return color;
}

void fragment() {
	float t = moving ? elapsed : 0.0;
	vec2 pixels = UV * panel_size;
	vec3 color;
	if (world == 1) { color = stadium(UV, pixels, t); }
	else if (world == 2) { color = woods(UV, pixels, t); }
	else {
		float blend = smoothstep(0.38, 0.62, UV.x);
		color = mix(stadium(UV, pixels, t), woods(UV, pixels, t), blend);
	}
	float alpha = 1.0;
	if (corner_radius > 0.0 && pixels.y < corner_radius) {
		vec2 q = abs(pixels - panel_size * 0.5) - (panel_size * 0.5 - vec2(corner_radius));
		float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner_radius;
		alpha = 1.0 - smoothstep(-0.5, 0.5, edge);
	}
	COLOR = vec4(color, alpha);
}
