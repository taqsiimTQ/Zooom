shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never;

uniform vec3 hot : source_color = vec3(1.0, 0.3, 0.78);
uniform vec3 deep : source_color = vec3(0.55, 0.05, 0.6);

varying vec3 local;

void vertex() {
	local = normalize(VERTEX);
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, 2.0);
	// Thin rings of light that wobble and slide around a soft, glassy ball.
	float angle = atan(local.z, local.x);
	float wobble = sin(angle * 2.0 + TIME * 4.0) * 0.9 + sin(angle * 3.0 - TIME * 6.0) * 0.5;
	float ring = pow(0.5 + 0.5 * sin(local.y * 15.0 + wobble - TIME * 6.0), 5.0);
	float ring2 = pow(0.5 + 0.5 * sin(local.x * 11.0 - wobble + TIME * 4.0), 8.0) * 0.5;
	float core = exp(-pow((1.0 - facing) * 3.2, 2.0));
	float edge = smoothstep(0.0, 0.35, facing);
	float glow = clamp(max(ring, ring2) * 0.8 + core * 0.55 + rim * 0.45, 0.0, 1.0);
	ALBEDO = mix(deep, hot, glow) + vec3(0.5, 0.35, 0.45) * core * glow;
	ALPHA = clamp(0.4 + glow * 0.6, 0.0, 1.0) * edge;
}
