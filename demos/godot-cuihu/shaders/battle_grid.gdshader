shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Per-instance tile encoding via MultiMesh INSTANCE_CUSTOM:
//   r: state (0=off, 1=move_blue, 2=range_gold, 3=aoe_crimson, 4=qinggong_cyan, 5=self_jade, 6=base_outline)
//   g: hover/active focus (0..1)
//   b: ripple wave distance seed
//   a: master visibility alpha (0..1)
uniform float anim_time = 0.0;
uniform float is_dusk = 0.0;
uniform float snow_amount = 0.0;
// 任务 #3：地格半透明化。fill_scale 压低整块填色，让青石纹理透出来；描边保持清晰
uniform float fill_scale = 0.72;
uniform float base_fill_alpha = 0.035;
uniform float base_rim_alpha = 0.24;
// 野外棋盘用：常驻底格只在格子交界画一条细线，不填色，草和土完整露出来
uniform float base_line_only = 0.0;
uniform vec3 base_line_color : source_color = vec3(0.80, 0.84, 0.58);

varying vec4 v_tile_data;

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

void vertex() {
	v_tile_data = INSTANCE_CUSTOM;
}

void fragment() {
	float vis = v_tile_data.a;
	int state = int(round(v_tile_data.r));
	if (vis <= 0.01 || state <= 0) {
		discard;
	}

	// Inset rounded square inside each 1.10m cell -> crisp natural bluestone gaps, zero grid clutter
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float sdf = sd_rounded_box(p, vec2(0.86, 0.86), 0.16);
	bool line_cell = state == 6 && base_line_only > 0.5;
	if (line_cell ? max(abs(p.x), abs(p.y)) < 0.962 : sdf > 0.0) {
		discard;
	}

	float hover = clamp(v_tile_data.g, 0.0, 1.0);
	float seed = v_tile_data.b;
	float pulse = 0.5 + 0.5 * sin(anim_time * 3.1 - seed * 0.72);

	// Crisp bright inner border + faint dark outer micro-bevel for readability over both wet stone & white snow
	float border_mask = smoothstep(-0.115, -0.045, sdf);
	float outer_ink = smoothstep(-0.032, -0.004, sdf);
	float center_grad = 1.0 - clamp(length(p) * 0.58, 0.0, 0.65);

	// Palette tuned to 《逸剑风云决》 tactical slab elegance
	vec3 fill_col = vec3(0.22, 0.50, 0.84);
	vec3 rim_col = vec3(0.76, 0.92, 1.00);
	float fill_alpha = 0.34;
	float rim_alpha = 0.86;

	if (state == 1) {
		// Move reachable: Misty lake-blue fill + crisp pale ice-white border
		fill_col = mix(vec3(0.20, 0.48, 0.84), vec3(0.16, 0.42, 0.80), snow_amount * 0.45);
		rim_col = vec3(0.78, 0.93, 1.00);
		fill_alpha = mix(0.32, 0.42, snow_amount * 0.5 + hover * 0.5);
		rim_alpha = mix(0.82, 0.98, hover);
	} else if (state == 2) {
		// Skill casting range: Antique amber-gold fill + bright imperial gold rim
		fill_col = vec3(0.84, 0.62, 0.16);
		rim_col = vec3(1.00, 0.90, 0.48);
		fill_alpha = mix(0.28, 0.38, snow_amount * 0.45 + hover * 0.45);
		rim_alpha = mix(0.82, 0.96, hover);
	} else if (state == 3) {
		// Skill AOE impact footprint: Vivid vermilion-crimson fill + fiery scarlet-gold rim
		fill_col = vec3(0.88, 0.16, 0.13);
		rim_col = vec3(1.00, 0.46, 0.32);
		fill_alpha = mix(0.46, 0.58, pulse * 0.45 + hover * 0.45);
		rim_alpha = 0.96;
	} else if (state == 4) {
		// Qinggong (踏雪无痕) vault destination: Frost-jade cyan fill + snow-white rim
		fill_col = vec3(0.14, 0.72, 0.84);
		rim_col = vec3(0.86, 0.99, 1.00);
		fill_alpha = mix(0.34, 0.46, hover);
		rim_alpha = mix(0.86, 0.98, hover);
	} else if (state == 5) {
		// Self Qi buff highlight: Luminous golden-jade pulse
		fill_col = vec3(0.92, 0.74, 0.24);
		rim_col = vec3(1.00, 0.95, 0.68);
		fill_alpha = 0.42 + pulse * 0.12;
		rim_alpha = 0.96;
	}

	// Hover elevates brightness cleanly without harsh glare
	fill_col = mix(fill_col, rim_col, hover * 0.34 + pulse * 0.08);
	vec3 col = mix(fill_col * (0.86 + 0.22 * center_grad), rim_col * (1.06 + 0.12 * pulse), border_mask);
	// Subtle ink edge framing improves crispness on snow-covered bluestone
	col = mix(col, col * 0.35, outer_ink * (0.28 + 0.32 * snow_amount));

	float dusk_lift = mix(1.0, 1.12, is_dusk);
	float alpha = mix(fill_alpha * fill_scale, rim_alpha, border_mask) * vis;
	// Subtle corner ornament sparkle on hovered / AOE tiles
	float corner_glint = smoothstep(0.68, 0.85, max(abs(p.x), abs(p.y))) * smoothstep(0.55, 0.82, min(abs(p.x), abs(p.y)));
	col += rim_col * corner_glint * (0.22 * hover + (state == 3 ? 0.18 : 0.0));

	ALBEDO = col * dusk_lift;
	ALPHA = clamp(alpha, 0.0, 0.96);

	if (state == 6) {
		// 全场常驻底格：极淡填色 + 一圈细描边，只用来读格子，不抢画面
		float thin = smoothstep(-0.075, -0.035, sdf);
		vec3 base_col = mix(vec3(0.86, 0.90, 0.86), vec3(0.62, 0.70, 0.78), snow_amount);
		float base_a = mix(base_fill_alpha, base_rim_alpha * mix(1.0, 1.25, is_dusk), thin) * vis;
		ALBEDO = mix(base_col * 0.9, base_col, thin);
		ALPHA = clamp(base_a, 0.0, 0.5);
		if (line_cell) {
			ALBEDO = mix(base_line_color, vec3(0.42, 0.52, 0.64), snow_amount * 0.7) * mix(1.0, 0.62, is_dusk);
			ALPHA = 0.42 * vis;
		}
	}
}
