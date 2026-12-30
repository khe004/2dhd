shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// 灼烧（看板 #136）：十来缕火苗从腿边烧起，往上蹿、变细、脱开再散掉。边缘柔、半透明，芯子近白，往外由橙变淡粉。
// 一前一后两层夹着人：身后那层高，身前那层只到腰，脸露在外面。

uniform float front = 1.0; // 1 身前，0 身后
uniform vec2 px = vec2(80.0, 88.0); // 这一层有多少个像素
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;

const int TONGUES = 16;

float hash(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.27);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.3) * 0.30 + noise(p * 4.3 + 19.1) * 0.15;
}

void vertex() {
	vec2 xz = vec2(INV_VIEW_MATRIX[2].x, INV_VIEW_MATRIX[2].z);
	vec3 fwd = (dot(xz, xz) > 1e-6) ? normalize(vec3(xz.x, 0.0, xz.y)) : vec3(0.0, 0.0, 1.0);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
	vec4 at = MODEL_MATRIX[3];
	at.xyz += fwd * mix(-0.10, 0.12, front);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(fwd, 0.0), at);
}

void fragment() {
	vec2 p = floor(UV * px) + 0.5;
	p = vec2(p.x - px.x * 0.5, px.y - p.y); // 原点在脚下，y 朝上
	float t = TIME + seed * 1.7 + front * 5.3;
	// 越高晃得越厉害
	vec2 w = p;
	w.x += (fbm(vec2(p.x * 0.05, p.y * 0.055 - t * 1.9)) - 0.5) * (9.0 + p.y * 0.36);
	float heat = 0.0;
	for (int i = 0; i < TONGUES; i++) {
		float k = float(i) + front * 31.0;
		float life = t * (0.75 + 0.45 * hash(vec2(k, 2.0))) + hash(vec2(k, 5.0)) * 9.0;
		float n = floor(life);
		float a = life - n;
		float r1 = hash(vec2(k + 0.5, n * 0.37 + seed));
		float r2 = hash(vec2(k + 3.5, n * 0.61 + seed));
		float s = (i % 2 == 0) ? -1.0 : 1.0;
		float x0 = s * mix(mix(13.0, 3.0, front), mix(27.0, 21.0, front), r1);
		float top = mix(mix(40.0, 78.0, r2), mix(18.0, 44.0, r2), front);
		vec2 c = vec2(x0 * (1.0 - 0.25 * a), 5.0 + top * a);
		float rad = mix(4.6, 7.6, r2) * mix(1.35, 1.0, front) * smoothstep(-0.05, 0.22, a) * pow(1.0 - a, 0.55) + 0.01;
		vec2 d = (w - c) / (rad * vec2(0.80, 1.9));
		heat += exp(-dot(d, d) * 1.6) * (1.0 - 0.45 * a);
	}
	// 往上流的噪声把整团火撕成一缕一缕
	float tear = fbm(vec2(w.x * 0.17 + seed, p.y * 0.085 - t * 3.0));
	float f = min(heat, 1.25) * smoothstep(0.24, 0.72, tear) * 1.05;
	float hi = clamp(p.y / px.y, 0.0, 1.0);
	float a = smoothstep(0.03, 0.40, f) * mix(0.92, 0.45, smoothstep(0.15, 0.8, hi));
	a *= smoothstep(0.0, 4.0, p.y) * smoothstep(px.x * 0.5, px.x * 0.5 - 6.0, abs(p.x));
	if (front > 0.5) {
		a *= 0.86 * (1.0 - smoothstep(28.0, 46.0, p.y));
	}
	vec3 col = mix(vec3(0.93, 0.50, 0.36), vec3(0.98, 0.56, 0.22), smoothstep(0.04, 0.25, f));
	col = mix(col, vec3(1.0, 0.78, 0.42), smoothstep(0.32, 0.66, f));
	col = mix(col, vec3(1.0, 0.92, 0.70), smoothstep(0.70, 1.10, f));
	col = mix(col, vec3(0.98, 0.70, 0.58), smoothstep(0.35, 0.8, hi) * 0.6);
	ALBEDO = pow(col, vec3(2.2)); // 上面写的是屏幕上看到的颜色
	ALPHA = a * strength;
	if (ALPHA < 0.01) {
		discard;
	}
}
