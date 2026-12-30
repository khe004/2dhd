shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// 大地图上罩着没开的地方的云：几团圆叠出来，按像素取整，边上化开，慢慢飘
uniform float seed = 0.0;
uniform float dim = 1.0;
uniform vec3 top_color : source_color = vec3(0.93, 0.94, 0.91);
uniform vec3 low_color : source_color = vec3(0.70, 0.76, 0.76);
const vec2 GRID = vec2(256.0, 128.0);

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
	VERTEX.x += sin(TIME * 0.12 + NODE_POSITION_WORLD.x * 0.7 + NODE_POSITION_WORLD.z) * 0.35;
}

void fragment() {
	vec2 uv = (floor(UV * GRID) + 0.5) / GRID;
	vec2 p = (uv * 2.0 - 1.0) * vec2(2.0, -1.0);
	float drift = TIME * 0.02;
	float n = vnoise(p * 2.4 + vec2(seed + drift, seed * 1.7)) * 0.55 + vnoise(p * 5.3 + vec2(seed * 3.1 - drift, 4.0)) * 0.30 + vnoise(p * 11.0 + seed) * 0.15;
	float body = 1.0 - length(p * vec2(0.52, 1.02)) + (n - 0.5) * 0.85;
	float a = smoothstep(0.02, 0.46, body);
	float lit = clamp(0.5 + p.y * 0.55 + (n - 0.5) * 1.1, 0.0, 1.0);
	lit = floor(lit * 5.0 + 0.5) / 5.0;
	ALBEDO = mix(low_color, top_color, lit) * dim;
	ALPHA = floor(a * 6.0 + 0.5) / 6.0 * 0.92;
}
