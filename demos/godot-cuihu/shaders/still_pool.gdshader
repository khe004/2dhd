shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// 小水池的静水（任务 #80，解剑池）：不接平面倒影，按美术像素取整的细波纹，靠粗糙度低反天光。
const float PX = 0.0175;
uniform vec3 deep_color : source_color = vec3(0.075, 0.150, 0.150);
uniform vec3 light_color : source_color = vec3(0.230, 0.360, 0.330);
varying vec3 v_wp;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = (floor(v_wp.xz / (PX * 2.0)) + 0.5) * PX * 2.0;
	float t = floor(TIME * 6.0) / 6.0;
	float n = vnoise(p * vec2(1.6, 4.2) + vec2(t * 0.10, t * 0.16)) * 0.65 + vnoise(p * vec2(4.0, 9.0) - vec2(t * 0.16, 0.0)) * 0.35;
	float band = floor(smoothstep(0.30, 0.78, n) * 4.0) / 4.0;
	ALBEDO = mix(deep_color, light_color, band);
	ROUGHNESS = 0.16;
	SPECULAR = 0.55;
}
