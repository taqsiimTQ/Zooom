shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never, cull_disabled;

// Ripple of bent space spreading across the wall. progress goes from 0 to 1.
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float front = 0.15 + 0.75 * (1.0 - pow(1.0 - progress, 3.0));
	front += 0.008 * sin(angle * 9.0 + progress * 12.0);
	float ring = exp(-pow((r - front) / 0.045, 2.0));
	float inner = 0.55 * exp(-pow((r - front * 0.6) / 0.03, 2.0));
	float haze = 0.3 * smoothstep(front, front * 0.2, r);
	float flash = exp(-r * 9.0) * (1.0 - smoothstep(0.0, 0.35, progress));
	float light = clamp(ring + inner + flash, 0.0, 1.0);
	ALBEDO = mix(vec3(0.3, 0.05, 0.7), vec3(1.4, 0.55, 1.2), light);
	ALPHA = clamp(light + haze, 0.0, 1.0) * (1.0 - progress) * smoothstep(1.0, 0.9, r);
}
