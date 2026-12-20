shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Layer C: 3D Triple-Helix Rising Qi Ribbons wrapping around the 2D swordsman sprite
// Rich chromatic plasma streams with sparkling energy packets & gentle face-band clarity!

uniform float qi_phase = 0.0;
uniform float aura_strength : hint_range(0.0, 2.0) = 1.0;
uniform float intensity : hint_range(0.0, 4.0) = 1.15;

uniform vec3 core_color : source_color = vec3(0.88, 1.00, 1.00);
uniform vec3 mid_color : source_color = vec3(0.02, 0.80, 1.00);
uniform vec3 outer_color : source_color = vec3(0.01, 0.28, 0.96);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	if (aura_strength <= 0.004) {
		discard;
	}

	float u = UV.x;
	float v = UV.y;

	float end_fade = smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.76, 1.0, u));

	// High-speed streaming qi filaments & shimmering plasma packets
	float stream_u = u * 4.5 - qi_phase * 2.05;
	float n_main = vnoise(vec2(stream_u * 2.3, v * 3.2 + qi_phase * 0.9));
	float n_fine = vnoise(vec2(stream_u * 6.0, v * 7.8 - qi_phase * 1.7));

	float center_shift = (n_main - 0.5) * 0.30;
	float dist_center = abs((v - 0.5) * 2.0 + center_shift);
	float silk_core = exp(-pow(dist_center * 3.8, 2.0));
	float silk_halo = 1.0 - smoothstep(0.18, 1.0, dist_center);

	// Lively dashed energy pulses racing upward (organic qi wisps instead of rigid white rings!)
	float pulse_packet = 0.22 + 0.78 * pow(0.5 + 0.5 * sin(u * 12.0 - qi_phase * 6.6 + n_main * 3.1), 1.9);
	float filament_break = smoothstep(0.28, 0.82, n_main * 0.60 + n_fine * 0.40);

	// Gently soften front-facing ribbon luminance right across face height (u ~ 0.58..0.82) so face stays crystal clear
	float face_band = exp(-pow((u - 0.68) * 6.5, 2.0));
	float face_clarity = mix(1.0, 0.55, face_band);

	float raw_e = (silk_core * 0.72 + silk_halo * 0.78 * filament_break) * pulse_packet * end_fade * face_clarity * aura_strength;
	if (raw_e <= 0.015) {
		discard;
	}

	float shaped_e = raw_e / (1.0 + raw_e * 0.40);
	vec3 col = mix(outer_color, mid_color, smoothstep(0.08, 0.62, silk_halo));
	// Only bright pulse peaks touch core_color -> keeps ribbons richly colored!
	col = mix(col, core_color * 1.15, clamp(silk_core * pulse_packet * 0.52, 0.0, 0.55));

	ALBEDO = col * shaped_e * intensity;
	ALPHA = clamp(shaped_e * 0.88, 0.0, 1.0);
}
