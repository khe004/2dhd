shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 4.0) = 1.25;
uniform float sweep_dir : hint_range(-1.0, 1.0) = 1.0;
uniform float pixel_steps_u : hint_range(16.0, 128.0) = 60.0;
uniform float pixel_steps_v : hint_range(8.0, 64.0) = 20.0;
uniform vec3 core_color : source_color = vec3(0.95, 1.0, 1.0);
uniform vec3 mid_color : source_color = vec3(0.14, 0.88, 0.78);
uniform vec3 edge_color : source_color = vec3(0.06, 0.42, 0.96);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	// Quantize UV for crisp HD-2D pixel-art crescent silhouette
	vec2 puv = vec2(
		(floor(UV.x * pixel_steps_u) + 0.5) / pixel_steps_u,
		(floor(UV.y * pixel_steps_v) + 0.5) / pixel_steps_v
	);

	// Sweep coordinate along arc length (0 = trailing end, 1 = leading tip)
	float u = sweep_dir >= 0.0 ? puv.x : (1.0 - puv.x);
	float v = puv.y; // 0 = inner concave edge, 1 = outer cutting edge

	// Leading head races ahead quickly, trailing tail dissolves behind
	float head = clamp(progress * 2.15 + 0.24, 0.0, 1.30);
	float tail = clamp((progress - 0.14) * 1.48, -0.15, 1.15);

	float head_mask = 1.0 - smoothstep(head - 0.07, head + 0.02, u);
	float tail_mask = smoothstep(tail - 0.12, tail + 0.22, u);
	float arc_fade = pow(sin(clamp(u, 0.0, 1.0) * 3.14159265), 0.48);

	// Radial crescent profile: razor sharp outer cutting arc, airy inner jade wake
	float outer_edge = 1.0 - smoothstep(0.84, 1.00, v);
	float inner_taper = smoothstep(0.08 + (1.0 - arc_fade) * 0.34, 0.62, v);
	float crescent = outer_edge * inner_taper;

	// Crisp stepped energy streaks flowing along blade arc
	float streak = 0.72 + 0.28 * sin(v * 20.0 + u * 10.0 - progress * 14.0);
	float noise = hash21(floor(vec2(UV.x * pixel_steps_u, UV.y * pixel_steps_v)));
	float dissolve_thresh = clamp((progress - 0.54) / 0.46, 0.0, 1.0);
	float pixel_keep = step(dissolve_thresh * 0.90, noise * 0.62 + crescent * 0.58);

	float env_alpha = head_mask * tail_mask * crescent * arc_fade * streak * pixel_keep;
	float life_fade = (1.0 - smoothstep(0.46, 1.0, progress)) * smoothstep(0.0, 0.06, progress);
	float mask = env_alpha * life_fade;

	if (mask <= 0.015) {
		discard;
	}

	// Distinct 3-stop chromatic gradient: azure outer wake -> rich emerald-cyan mid -> incandescent white-cyan cutting ridge
	vec3 col = mix(edge_color, mid_color, smoothstep(0.14, 0.56, v));
	float core_ridge = exp(-pow((v - 0.78) * 9.5, 2.0)) * smoothstep(0.18, 0.75, arc_fade) * (1.0 - dissolve_thresh);
	float tip_hot = smoothstep(head - 0.22, head - 0.02, u) * smoothstep(0.48, 0.86, v);
	col = mix(col, core_color * 1.45, clamp(core_ridge * 0.95 + tip_hot * 0.65, 0.0, 1.0));

	ALBEDO = col * mask * intensity;
	ALPHA = clamp(mask * intensity, 0.0, 1.0);
}
