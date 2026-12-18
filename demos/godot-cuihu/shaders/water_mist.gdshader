shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec3 mist_color : source_color = vec3(0.84, 0.93, 0.90);
uniform float mist_opacity : hint_range(0.0, 1.0) = 0.24;
uniform float density_scale = 1.0;
uniform float flow_speed = 0.22;
uniform vec2 flow_dir = vec2(0.35, 0.85);
uniform float noise_scale = 2.6;
uniform float phase_seed = 0.0;

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	vec2 h = fract((p3.xx + p3.yz) * p3.zy);
	float ang = h.x * 6.2831853;
	return vec2(cos(ang), sin(ang));
}

float gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(hash22(i), f);
	float b = dot(hash22(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(hash22(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(hash22(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.5 + 0.5;
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	for (int i = 0; i < 3; i++) {
		v += gnoise(p) * amp;
		p = p * 2.04 + vec2(5.2, -3.7);
		amp *= 0.48;
	}
	return v;
}

void fragment() {
	// Soft elliptical radial falloff so quad edges are 100% invisible
	vec2 centered = UV * 2.0 - 1.0;
	float r = length(centered);
	float radial = smoothstep(1.0, 0.18, r);
	radial = radial * radial;

	vec2 drift = flow_dir * (TIME * flow_speed);
	float n1 = fbm(UV * noise_scale + drift + vec2(phase_seed, -phase_seed * 0.7));
	float n2 = fbm(UV * (noise_scale * 1.75) - drift * 0.65 + vec2(phase_seed * 1.3 + 4.1, 2.7));
	float wisp = smoothstep(0.42, 0.84, n1 * 0.60 + n2 * 0.40);

	float alpha = radial * wisp * mist_opacity * density_scale;
	ALBEDO = mist_color;
	ALPHA = clamp(alpha, 0.0, 0.45);
}
