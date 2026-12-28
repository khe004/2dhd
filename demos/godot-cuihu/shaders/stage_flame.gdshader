shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// 火盆里的火：像素火苗，三档颜色（看板 #128）。绕竖轴朝着镜头
uniform float px_w = 30.0;
uniform float px_h = 44.0;
uniform float seed = 0.0;
uniform float power : hint_range(0.0, 1.5) = 1.0;

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	vec3 f = normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z));
	vec3 rt = cross(vec3(0.0, 1.0, 0.0), f);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(rt, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(f, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	vec2 g = vec2(px_w, px_h);
	vec2 uv = (floor(UV * g) + 0.5) / g;
	float y = 1.0 - uv.y;
	float s = floor(TIME * 14.0) / 14.0;
	float n = vn(vec2(uv.x * 5.0 + seed, y * 3.4 - s * 3.6)) * 0.62 + vn(vec2(uv.x * 11.0 + seed, y * 7.0 - s * 6.0)) * 0.38;
	float x = abs(uv.x - 0.5 + (n - 0.5) * 0.34 * y) * 2.0;
	float body = (1.0 - x * (1.0 + y * 0.9)) * 1.15 - y * (0.95 / max(power, 0.01)) + (n - 0.35) * 0.9 * (0.3 + y);
	if (body <= 0.10) discard;
	vec3 c = body > 0.62 ? vec3(1.0, 0.86, 0.46) : (body > 0.32 ? vec3(1.0, 0.50, 0.12) : vec3(0.78, 0.17, 0.04));
	ALBEDO = c * (body > 0.62 ? 2.4 : 1.8);
	ALPHA = 1.0;
}
