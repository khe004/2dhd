shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// 灼烧以外的负面状态（看板 #136）。和灼烧（status_flame）一个质感：柔边、半透明，前后两层裹着人，脸露在外面。
// layer：0 身后，1 身前，2 贴地。

uniform int kind = 1; // 1 中毒 2 寒霜 3 流血 4 卸劲 5 封步 6 缠身 7 破体 8 扣脉 9 绵劲 10 内伤 11 破甲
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
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(fwd, 0.0), at);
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
		} else if (kind == 4) {
			// 卸劲：灰白的力气顺着手臂往下泄，拖成一缕一缕
			vec2 w = p + (vec2(fbm(p * 0.05 + vec2(0.0, t * 0.35)), 0.5) - 0.5) * 16.0;
			float d = puffs(vec2(w.x, 46.0 - w.y), t, front, 0.45, 40.0, 2.0, 8.0);
			float f = min(d, 1.1) * smoothstep(0.34, 0.70, fbm(vec2(w.x * 0.20 + seed, w.y * 0.045 + t * 0.95)));
			a = smoothstep(0.03, 0.55, f) * mix(0.76, 0.62, front);
			col = mix(vec3(0.80, 0.80, 0.82), vec3(0.46, 0.46, 0.51), smoothstep(0.10, 0.75, f));
		} else if (kind == 5) {
			// 封步：脚边翻起土块，黄尘压着腿不散
			vec2 w = p + (vec2(fbm(p * 0.05 + vec2(t * 0.3, 0.0)), fbm(p * 0.05 + vec2(4.0, t * 0.25))) - 0.5) * 16.0;
			float d = puffs(w, t, front, 0.36, 17.0, 7.0, 8.5);
			float f = min(d, 1.2) * smoothstep(0.30, 0.70, fbm(vec2(w.x * 0.09 + seed, w.y * 0.14 - t * 0.35)));
			a = smoothstep(0.03, 0.70, f) * mix(0.76, 0.58, front);
			col = mix(vec3(0.82, 0.70, 0.48), vec3(0.50, 0.38, 0.23), smoothstep(0.10, 0.80, f));
			for (int i = 0; i < 5; i++) { // 围成一圈，两头高中间低，大小不一
				float k = float(i) + front * 13.0;
				float x0 = mix(-23.0, 21.0, (float(i) + 1.1 * hash(vec2(k, seed))) / 5.0);
				vec2 at = vec2(x0, mix(2.0 + 4.5 * x0 * x0 / 500.0, 9.0 - 4.5 * x0 * x0 / 500.0, 1.0 - front) + 2.0 * hash(vec2(k, 6.0)));
				vec2 d2 = (p - at) / vec2(mix(1.8, 5.2, hash(vec2(k, 2.0))), mix(1.8, 5.5, hash(vec2(k, seed + 1.0))));
				float bump = length(d2) + (noise(p * 0.45 + k) - 0.5) * 0.5;
				float in_ = 1.0 - smoothstep(0.60, 1.10, bump);
				col = mix(col, mix(vec3(0.30, 0.22, 0.14), vec3(0.66, 0.53, 0.34), clamp(d2.y * 0.8 - d2.x * 0.3, 0.0, 1.0)), in_);
				a = max(a, in_ * 0.82);
			}
		} else if (kind == 6) {
			// 缠身：几股暗青的劲像活蛇一样乱缠，粗细、斜度、松紧各不相同，时断时续
			float now = t - front * 5.3; // 前后两层要接得上
			vec4 ropes[5] = { // 高低、左右倾斜、粗细、快慢（负的是反着绕）
				vec4(9.0, 5.0, 3.4, 0.9), vec4(17.0, -8.5, 2.1, -1.3), vec4(24.0, 10.0, 3.9, 0.7),
				vec4(31.0, -4.0, 1.7, 1.6), vec4(21.0, 2.5, 1.4, -2.0)
			};
			vec2 w = p + (vec2(fbm(p * 0.075 + vec2(now * 0.30, seed)), fbm(p * 0.060 + vec2(seed + 5.0, now * 0.35))) - 0.5) * vec2(9.0, 15.0);
			for (int i = 0; i < 5; i++) {
				vec4 o = ropes[i];
				float k = float(i);
				float pull = noise(vec2(now * 0.9, k * 7.3 + seed)); // 各勒各的，不齐
				float rx = mix(21.0, 14.0, pull) + 2.0 * hash(vec2(k, seed));
				float x = (w.x - 3.0 * (hash(vec2(k, 4.0)) - 0.5)) / rx;
				if (abs(x) < 1.25) {
					float cx = clamp(x, -1.0, 1.0);
					float half_ = sqrt(max(1.0 - cx * cx, 0.0)) * mix(1.0, -1.0, front);
					float ang = atan(half_, cx);
					float mid = o.x + (hash(vec2(k, seed + 2.0)) - 0.5) * 5.0 + 5.0 * half_ + o.y * cx + 2.5 * sin(ang * 2.0 + now * o.w + k * 2.0);
					float along = 0.5 + 0.5 * sin(ang - now * o.w + k * 1.9); // 一头粗一头细，顺着身子游
					float wide = o.z * mix(0.45, 1.15, along) * mix(0.85, 1.2, noise(vec2(ang * 2.5 - now * o.w, k)));
					float dd = (w.y - mid) / wide;
					float over = max(abs(x) - 1.0, 0.0) * rx / 1.8;
					float body = exp(-dd * dd * 1.2 - over * over) * smoothstep(0.05, 0.50, along);
					body *= 0.45 + 0.8 * fbm(vec2(ang * 3.5 - now * o.w * 1.5, w.y * 0.22 + k * 5.0));
					float b = smoothstep(0.06, 0.75, body) * mix(0.62, 0.84, pull);
					vec3 c = mix(vec3(0.15, 0.23, 0.17), vec3(0.54, 0.62, 0.38), smoothstep(-0.4, 0.9, dd) * smoothstep(0.20, 0.95, body));
					col = mix(col, c, b / max(a + b * (1.0 - a), 0.001));
					a = a + b * (1.0 - a);
				}
			}
			float haze = min(puffs(w, t, front, 0.35, 34.0, 2.0, 7.0), 1.0) * smoothstep(0.42, 0.75, fbm(w * 0.11 + vec2(seed, -t * 0.4))) * 0.45;
			col = mix(col, vec3(0.26, 0.36, 0.26), haze * (1.0 - a) / max(a + haze * (1.0 - a), 0.001));
			a = a + haze * (1.0 - a);
		} else if (kind == 7) {
			// 破体：护体碎了，淡金的残片一片片剥开、飘远、散掉
			vec2 c = (p - vec2(0.0, 31.0)) / vec2(23.0, 33.0);
			float e = length(c) + (fbm(p * 0.12) - 0.5) * 0.16;
			float turn = atan(c.y, c.x) / TAU * 11.0 + 0.8 * (fbm(p * 0.07 + 3.0) - 0.5);
			float k = mod(floor(turn), 11.0) + front * 17.0;
			float life = t * 0.42 + hash(vec2(k, seed)) * 5.0;
			float g = fract(life);
			float gap = abs(fract(turn) - 0.5) * 2.0;
			float d = (e - 0.92 - 0.42 * g * g) / mix(0.09, 0.05, g);
			float f = exp(-d * d) * smoothstep(1.0, 0.55, gap + g * 0.5) * smoothstep(0.0, 0.12, g) * (1.0 - smoothstep(0.55, 1.0, g));
			f *= 0.6 + 0.6 * noise(p * 0.35 + k);
			float haze = exp(-pow((e - 0.95) / 0.22, 2.0)) * smoothstep(0.40, 0.75, fbm(p * 0.08 + vec2(t * 0.3, -t * 0.4))) * 0.35;
			a = max(smoothstep(0.04, 0.55, f) * 0.92, haze);
			col = mix(vec3(0.86, 0.68, 0.36), vec3(1.0, 0.94, 0.74), smoothstep(0.15, 0.80, f));
		} else if (kind == 8) {
			// 扣脉：几处穴道被扣住，暗紫的劲一跳一跳，中间有细丝连着
			vec2 dots[5] = { vec2(-13.0, 38.0), vec2(-8.0, 23.0), vec2(2.0, 32.0), vec2(9.0, 21.0), vec2(14.0, 36.0) };
			vec2 w = p + (vec2(fbm(p * 0.13 + vec2(0.0, t * 0.8)), fbm(p * 0.13 + vec2(6.0, -t * 0.8))) - 0.5) * 7.0;
			float f = 0.0;
			float core = 0.0;
			for (int i = 0; i < 5; i++) {
				float beat = pow(0.5 + 0.5 * sin(t * 4.2 - float(i) * 1.1), 4.0);
				float r2 = dot(w - dots[i], w - dots[i]);
				f = max(f, exp(-r2 / mix(7.0, 18.0, beat)) * mix(0.55, 1.0, beat));
				core = max(core, exp(-r2 / 2.5) * beat * 0.55);
				if (i > 0) {
					vec2 ab = dots[i] - dots[i - 1];
					float h = clamp(dot(w - dots[i - 1], ab) / dot(ab, ab), 0.0, 1.0);
					float ds = length(w - dots[i - 1] - ab * h);
					f = max(f, exp(-ds * ds / 2.2) * (0.35 + 0.60 * noise(vec2(h * 5.0 - t * 3.0, float(i)))));
				}
			}
			a = smoothstep(0.08, 0.80, f) * mix(0.55, 0.88, front);
			col = mix(vec3(0.38, 0.17, 0.46), vec3(0.58, 0.32, 0.68), smoothstep(0.3, 0.9, f));
			col = mix(col, vec3(0.96, 0.82, 1.0), core);
		} else if (kind == 9) {
			// 绵劲：青灰的劲在身子里一圈圈荡开
			vec2 c = p - vec2(0.0, 27.0) + (vec2(fbm(p * 0.07 + vec2(t * 0.3, 0.0)), fbm(p * 0.07 + vec2(3.0, t * 0.3))) - 0.5) * 10.0;
			float r = length(c * vec2(1.0, 0.85));
			float f = 0.0;
			for (int i = 0; i < 3; i++) {
				float g = fract((t - front * 5.3) * 0.40 + float(i) / 3.0);
				float d = (r - 4.0 - 26.0 * g) / mix(1.5, 3.2, g);
				f += exp(-d * d) * smoothstep(0.0, 0.15, g) * pow(1.0 - g, 0.8);
			}
			f *= 0.35 + 0.95 * smoothstep(0.30, 0.70, fbm(vec2(atan(c.y, c.x) * 1.5 + seed, r * 0.08 - t * 0.6)));
			a = smoothstep(0.03, 0.75, f) * mix(0.66, 0.50, front);
			col = mix(vec3(0.24, 0.44, 0.44), vec3(0.52, 0.72, 0.68), smoothstep(0.10, 0.80, f));
		} else if (kind == 10) {
			// 内伤：胸口一团瘀紫，跟着心跳涨缩，往外渗几丝
			float beat = pow(0.5 + 0.5 * sin((t - front * 5.3) * 3.0), 3.0);
			vec2 w = p + (vec2(fbm(p * 0.09 + vec2(0.0, -t * 0.4)), fbm(p * 0.09 + vec2(5.0, -t * 0.45))) - 0.5) * 15.0;
			vec2 c = w - vec2(1.0, 31.0);
			float rad = mix(mix(14.0, 7.5, front), mix(18.0, 10.5, front), beat);
			float f = exp(-dot(c, c) / (rad * rad)) * (0.35 + 0.95 * smoothstep(0.28, 0.68, fbm(w * 0.12 + vec2(seed, -t * 0.5))));
			a = smoothstep(0.08, 0.75, f) * mix(0.55, 0.80, beat);
			col = mix(vec3(0.58, 0.34, 0.54), vec3(0.27, 0.10, 0.29), smoothstep(0.15, 0.75, f));
		} else {
			// 破甲：身上裂出几道冷光，铁锈色的碎屑往下掉
			float crack = 1.0 - smoothstep(0.0, 0.055, abs(noise(p * 0.17 + seed * 3.0) - 0.5));
			vec2 c = (p - vec2(0.0, 27.0)) / vec2(12.0, 15.0);
			crack *= (1.0 - smoothstep(0.6, 1.0, length(c))) * front * (0.35 + 0.65 * smoothstep(0.45, 0.65, noise(vec2(p.y * 0.08 - t * 1.1, seed))));
			float d = puffs(vec2(p.x, 36.0 - p.y), t, front, 0.5, 30.0, 4.0, 6.5) * smoothstep(0.36, 0.70, fbm(p * 0.13 + vec2(0.0, t * 0.8)));
			a = smoothstep(0.03, 0.6, d) * 0.50;
			col = vec3(0.60, 0.44, 0.32);
			float m = motes(p, t, 7.0, 0.55, 1.7, -1.0, 38.0, 1.3);
			float m2 = motes(vec2(-p.x, p.y), t + 3.7, 5.0, 0.70, 1.3, -1.0, 34.0, 1.3);
			m = max(m, m2);
			float glint = pow(0.5 + 0.5 * sin(t * 7.0 + floor(p.x / 7.0) * 2.1), 3.0);
			col = mix(col, mix(vec3(0.50, 0.32, 0.20), vec3(0.95, 0.92, 0.84), glint), smoothstep(0.1, 0.5, m));
			a = max(a, smoothstep(0.08, 0.6, m) * 0.95);
			col = mix(col, vec3(0.88, 0.93, 0.98), crack);
			a = max(a, crack * 0.6);
		}
		a *= smoothstep(-0.5, 3.5, p.y) * smoothstep(px.x * 0.5, px.x * 0.5 - 6.0, abs(p.x));
		if (front > 0.5) {
			a *= 1.0 - smoothstep(kind < 6 ? 30.0 : 40.0, kind < 6 ? 46.0 : 50.0, p.y); // 身前那层不盖脸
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
		} else { // 封步：脚下一圈裂开的土
			float still = fbm(p * 0.10 + seed);
			float vein = 1.0 - smoothstep(0.0, 0.05, abs(noise(p * 0.17 + seed) - 0.5));
			a = smoothstep(0.0, 0.30, still + 0.34 - r) * mix(0.46, 0.85, vein);
			col = mix(vec3(0.60, 0.47, 0.30), vec3(0.20, 0.14, 0.09), vein);
		}
		a *= edge;
	}
	ALBEDO = pow(col, vec3(2.2)); // 上面写的是屏幕上看到的颜色
	ALPHA = a * strength;
	if (ALPHA < 0.01) {
		discard;
	}
}
