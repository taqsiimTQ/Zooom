shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 center = vec2(0.5);
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(0.62, 0.22, 1.0);

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.545);
}

void fragment() {
	vec2 to = SCREEN_UV - center;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float dist = length(to * vec2(aspect, 1.0));
	float edge = smoothstep(0.12, 0.95, dist);
	// Blur outward from the anchor; the middle stays sharp so you can aim.
	vec3 color = vec3(0.0);
	for (int i = 0; i < 10; i++) {
		float back = float(i) / 9.0 * 0.11 * strength * edge;
		color += texture(screen, SCREEN_UV - to * back).rgb;
	}
	color /= 10.0;
	// Thin streaks rushing past.
	float slot = atan(to.y, to.x * aspect) / 6.28318 * 110.0;
	float id = mod(floor(slot), 110.0);
	float line = smoothstep(0.5, 0.1, abs(fract(slot) - 0.5) * 3.0);
	float travel = fract(hash(id) + TIME * (1.4 + hash(id + 7.0)));
	float streak = line * step(0.72, hash(id + 3.0)) * smoothstep(0.22, 0.0, abs(dist - travel * 1.3));
	color += mix(tint, vec3(1.0, 0.7, 0.95), hash(id + 5.0)) * streak * edge * strength * 0.55;
	color = mix(color, color * 0.55 + tint * 0.2, edge * strength * 0.55);
	COLOR = vec4(color, 1.0);
}
