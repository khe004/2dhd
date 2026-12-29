shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// 中毒、寒霜、流血、太极（看板 #136）。和灼烧（status_flame）一个质感：柔边、半透明，前后两层裹着人，脸露在外面。
// layer：0 身后，1 身前，2 贴地。

uniform int kind = 1; // 1 中毒 2 寒霜 3 流血 4 太极
uniform int layer = 1;
uniform vec2 px = vec2(80.0, 88.0); // 这一层有多少个像素
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;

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
	if (layer < 2) {
		vec2 xz = vec2(INV_VIEW_MATRIX[2].x, INV_VIEW_MATRIX[2].z);
		vec3 fwd = (dot(xz, xz) > 1e-6) ? normalize(vec3(xz.x, 0.0, xz.y)) : vec3(0.0, 0.0, 1.0);
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
		vec4 at = MODEL_MATRIX[3];
		at.xyz += fwd * mix(-0.10, 0.12, float(layer));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(fwd, 0.0), at);
	}
}

// 一团团会长大、飘走、散掉的气。rise 飘多高，drift 往两边散多远，返回浓度
float puffs(vec2 p, float t, float front, float speed, float rise, float drift, float size) {
	float sum = 0.0;
	for (int i = 0; i < 10; i++) {
		float k = float(i) + front * 31.0;
		float life = t * speed * (0.75 + 0.5 * hash(vec2(k, 2.0))) + hash(vec2(k, 5.0)) * 9.0;
		float n = floor(life);
		float a = life - n;
		float r1 = hash(vec2(k + 0.5, n * 0.37 + seed));
		float r2 = hash(vec2(k + 3.5, n * 0.61 + seed));
		float s = (i % 2 == 0) ? -1.0 : 1.0;
		vec2 c = vec2(s * (mix(mix(11.0, 3.0, front), mix(24.0, 19.0, front), r1) + drift * a), 5.0 + rise * mix(0.5, 1.0, r2) * a);
		float rad = size * mix(0.7, 1.15, r2) * mix(0.55, 1.25, a);
		vec2 d = (p - c) / (rad * vec2(1.15, 1.0));
		sum += exp(-dot(d, d) * 1.6) * smoothstep(0.0, 0.2, a) * (1.0 - smoothstep(0.45, 1.0, a));
	}
	return sum;
}

// 软边的小点。up = 1 往上飘，-1 往下落；long 拖多长的尾巴
float motes(vec2 p, float t, float cols, float speed, float size, float up, float top, float long) {
	float w = 52.0 / cols;
	float c = floor((p.x + 26.0) / w);
	if (c < 0.0 || c >= cols) {
		return 0.0;
	}
	float r = hash(vec2(c, seed + 3.0 + float(layer) * 11.0));
	float life = t * speed * (0.7 + 0.6 * r) + r * 7.0;
	float a = fract(life);
	float x = -26.0 + (c + 0.3 + 0.4 * hash(vec2(c, floor(life)))) * w;
	float y = up > 0.0 ? a * top : (1.0 - a * a) * top;
	vec2 d = p - vec2(x, y);
	d.y = (d.y * up < 0.0) ? d.y / long : d.y; // 尾巴拖在走过来的那一边
	return exp(-dot(d, d) / (size * size)) * smoothstep(0.0, 0.15, a) * (1.0 - smoothstep(0.7, 1.0, a));
}

void fragment() {
	vec2 p = floor(UV * px) + 0.5;
	float t = TIME + seed * 1.7;
	vec3 col = vec3(1.0);
	float a = 0.0;
	if (layer < 2) {
		float front = float(layer);
		p = vec2(p.x - px.x * 0.5, px.y - p.y); // 原点在脚下，y 朝上
		t += front * 5.3;
		if (kind == 1) {
			// 毒气：慢慢往上翻卷，暗绿发浊，薄的地方透黄绿
			vec2 w = p + (vec2(fbm(p * 0.05 + vec2(t * 0.25, -t * 0.55)), fbm(p * 0.05 + vec2(9.0, -t * 0.5))) - 0.5) * 22.0;
			float d = puffs(w, t, front, 0.42, 52.0, 3.0, 10.0);
			float curl = fbm(w * 0.10 + vec2(seed, -t * 0.7));
			float f = min(d, 1.2) * smoothstep(0.26, 0.68, curl);
			a = smoothstep(0.03, 0.60, f) * mix(0.80, 0.64, front);
			col = mix(vec3(0.62, 0.80, 0.36), vec3(0.34, 0.58, 0.22), smoothstep(0.05, 0.35, f));
			col = mix(col, vec3(0.19, 0.36, 0.17), smoothstep(0.35, 0.85, f));
			float m = motes(p, t, 4.0, 0.34, 1.1, 1.0, 50.0, 1.8);
			col = mix(col, vec3(0.80, 0.95, 0.48), m);
			a = max(a, m * 0.6);
		} else if (kind == 2) {
			// 寒气：贴着腿往下沉、往两边淌，里头飘着细雪和冰晶的闪光
			vec2 w = p + (vec2(fbm(p * 0.045 + vec2(t * 0.22, t * 0.16)), fbm(p * 0.05 + vec2(4.0, t * 0.2))) - 0.5) * 18.0;
			float d = puffs(w, t, front, 0.32, 30.0, 8.0, 8.5);
			float curl = fbm(vec2(w.x * 0.085 - t * 0.12 + seed, w.y * 0.17 + t * 0.35));
			float f = min(d, 1.2) * smoothstep(0.36, 0.72, curl);
			a = smoothstep(0.02, 0.85, f) * mix(0.70, 0.46, front);
			col = mix(vec3(0.52, 0.74, 0.92), vec3(0.88, 0.96, 1.0), smoothstep(0.10, 0.80, f));
			for (int i = 0; i < 5; i++) { // 脚边几片半透明的冰，亮一下暗一下
				float k = float(i) + front * 13.0;
				float x0 = mix(-23.0, 23.0, (float(i) + 0.5 * hash(vec2(k, seed))) / 4.5);
				float tall = mix(6.0, 13.0, hash(vec2(k, seed + 1.0))) * (0.6 + 0.4 * abs(x0) / 23.0);
				float dx = p.x - x0 - x0 * 0.022 * p.y;
				float wide = 2.7 * (1.0 - p.y / tall);
				float in_ = smoothstep(wide + 0.7, wide - 0.7, abs(dx)) * step(p.y, tall);
				float lit = 0.55 + 0.45 * smoothstep(0.0, tall, p.y) + 0.25 * sin(t * 1.6 + k * 2.4);
				col = mix(col, mix(vec3(0.46, 0.70, 0.90), vec3(0.95, 0.99, 1.0), clamp(lit - 0.4 * step(0.0, dx), 0.0, 1.0)), in_);
				a = max(a, in_ * 0.78);
			}
			float m = motes(p, t, 7.0, 0.20, 1.1, -1.0, 56.0, 1.2);
			col = mix(col, vec3(0.97, 1.0, 1.0), m);
			a = max(a, m * 0.95);
		} else if (kind == 3) {
			// 血：身上渗出来的细雾，隔一阵涌一下，血珠拖着尾巴往下掉
			float beat = 0.55 + 0.45 * pow(0.5 + 0.5 * sin(t * 2.6), 3.0);
			vec2 w = p + (vec2(fbm(p * 0.07 + vec2(0.0, t * 0.5)), fbm(p * 0.07 + vec2(5.0, t * 0.6))) - 0.5) * 14.0;
			float d = puffs(vec2(w.x * 1.25, 40.0 - w.y), t, front, 0.55, 30.0, 1.0, 7.0);
			float f = min(d, 1.1) * smoothstep(0.26, 0.66, fbm(vec2(w.x * 0.16 + seed, w.y * 0.07 + t * 1.1))) * beat;
			a = smoothstep(0.03, 0.48, f) * 0.78;
			col = mix(vec3(0.66, 0.15, 0.12), vec3(0.38, 0.03, 0.04), smoothstep(0.10, 0.60, f));
			float m = motes(p * vec2(1.7, 1.0), t, 5.0, 0.62, 1.75, -1.0, 32.0, 2.6);
			col = mix(col, vec3(0.50, 0.03, 0.04), smoothstep(0.1, 0.5, m));
			a = max(a, smoothstep(0.05, 0.9, m) * 0.85);
		} else {
			// 太极：一白一青两股气绕着身子转，转到身后就被人挡住
			for (int i = 0; i < 2; i++) {
				float k = float(i);
				float rx = 25.0;
				float ry = 6.5;
				float x = p.x / rx;
				if (abs(x) < 1.12) {
					float cx = clamp(x, -1.0, 1.0);
					float half_ = sqrt(max(1.0 - cx * cx, 0.0)) * mix(1.0, -1.0, front);
					float ang = atan(half_, cx);
					float behind = fract((ang - t * 2.3 - k * PI) / TAU); // 0 尾巴尖，1 头
					float mid = 24.0 + ry * half_ + 7.0 * sin(ang + k * PI) * 0.6 + (fbm(vec2(ang * 1.6, t * 0.9 + k * 7.0)) - 0.5) * 7.0;
					float wide = mix(1.0, 3.6, smoothstep(0.1, 0.9, behind)) * (1.0 + 0.7 * abs(cx));
					float dd = (p.y - mid) / wide;
					float over = max(abs(x) - 1.0, 0.0) * rx / 2.4;
					float body = exp(-dd * dd * 1.5 - over * over) * smoothstep(0.12, 0.75, behind) * (1.0 - smoothstep(0.96, 1.0, behind));
					body *= 0.25 + 1.05 * smoothstep(0.28, 0.70, fbm(vec2(ang * 3.4 + t * 1.6, p.y * 0.34 + k * 5.0)));
					vec3 c = (i == 0) ? mix(vec3(0.72, 0.88, 0.96), vec3(0.98, 1.0, 1.0), body) : mix(vec3(0.50, 0.70, 0.80), vec3(0.22, 0.42, 0.55), body);
					float b = smoothstep(0.02, 0.80, body) * mix(0.82, 0.70, front);
					col = mix(col, c, b / max(a + b, 0.001));
					a = max(a, b);
				}
			}
			float m = motes(p, t, 3.0, 0.30, 1.0, 1.0, 52.0, 2.2);
			col = mix(col, vec3(0.90, 0.98, 1.0), m);
			a = max(a, m * 0.7);
		}
		a *= smoothstep(-0.5, 3.5, p.y) * smoothstep(px.x * 0.5, px.x * 0.5 - 6.0, abs(p.x));
		if (front > 0.5) {
			a *= 1.0 - smoothstep(30.0, 46.0, p.y); // 身前那层只到胸口
		}
	} else {
		vec2 c = (p / px - 0.5) * 2.0;
		float r = length(c);
		float edge = 1.0 - smoothstep(0.75, 1.0, r);
		float n = fbm(p * 0.09 + vec2(t * 0.16, -t * 0.10) + seed);
		if (kind == 1) {
			a = smoothstep(0.0, 0.5, n + 0.30 - r) * 0.52;
			col = mix(vec3(0.44, 0.66, 0.26), vec3(0.16, 0.33, 0.15), smoothstep(0.1, 0.6, n + 0.30 - r));
		} else if (kind == 2) {
			float still = fbm(p * 0.10 + seed); // 霜不动
			float vein = 1.0 - smoothstep(0.0, 0.07, abs(noise(p * 0.15 + seed) - 0.5));
			a = smoothstep(0.0, 0.35, still + 0.38 - r) * 0.42;
			col = mix(vec3(0.62, 0.82, 0.94), vec3(0.96, 0.99, 1.0), vein);
		} else if (kind == 3) {
			float still = fbm(p * 0.10 + seed + 4.0);
			a = smoothstep(0.0, 0.18, still * 1.1 - 0.05 - r) * 0.70;
			col = mix(vec3(0.46, 0.06, 0.05), vec3(0.26, 0.02, 0.03), smoothstep(0.1, 0.4, still * 1.1 - r));
		} else {
			float ang = atan(c.y, c.x);
			float behind = fract((ang - t * 1.3) / TAU * 2.0);
			float one = step(0.5, fract((ang - t * 1.3) / TAU));
			float d = (r - 0.66 + (n - 0.5) * 0.18) / 0.13;
			a = exp(-d * d) * smoothstep(0.05, 0.9, behind) * (1.0 - smoothstep(0.94, 1.0, behind)) * 0.55;
			col = mix(vec3(0.90, 0.97, 1.0), vec3(0.28, 0.52, 0.68), one);
		}
		a *= edge;
	}
	ALBEDO = pow(col, vec3(2.2)); // 上面写的是屏幕上看到的颜色
	ALPHA = a * strength;
	if (ALPHA < 0.01) {
		discard;
	}
}
