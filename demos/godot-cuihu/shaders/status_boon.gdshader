shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// 正面状态（看板 #136）：形式统一，都是脚下一圈光环加身边漂浮的东西，靠颜色和漂浮物认是哪一种。
// layer：0 身后，1 身前，2 贴地的光环。

uniform int kind = 0; // 0 架招：金圈、菱晶 1 回血回气：绿圈、叶片 2 轻身：青白圈、气带 3 太极：白青两股气 4 剑气：竖着的小剑影 5 拳劲：一圈圈荡开的劲 6 蓄势：往上顶的尖 7 发狂：红火星
uniform int layer = 1;
uniform vec2 px = vec2(96.0, 96.0);
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float grow : hint_range(0.0, 1.0) = 1.0; // 刚亮起来时光环从小到大
uniform float age = 9.0; // 亮了几秒
uniform float seed = 0.0;
uniform vec3 pale = vec3(1.0, 0.95, 0.78);
uniform vec3 deep = vec3(0.86, 0.66, 0.30);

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

void vertex() {
	if (layer < 2) {
		vec2 xz = vec2(INV_VIEW_MATRIX[2].x, INV_VIEW_MATRIX[2].z);
		vec3 fwd = (dot(xz, xz) > 1e-6) ? normalize(vec3(xz.x, 0.0, xz.y)) : vec3(0.0, 0.0, 1.0);
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
		vec4 at = MODEL_MATRIX[3];
		at.xyz += fwd * mix(-0.10, 0.14, float(layer));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(fwd, 0.0), at);
	}
}

// 把一层颜色盖上去
void over(inout vec3 col, inout float a, vec3 c, float b) {
	float sum = a + b * (1.0 - a);
	col = mix(col, c, b / max(sum, 0.001));
	a = sum;
}

// 一条绕着身子转的气带。返回 x 浓度，y 离带子中线多远（-1 到 1）
vec2 ribbon(vec2 p, float mid0, float tilt, vec2 r, float wide, float speed, float phase, float len) {
	float x = p.x / r.x;
	if (abs(x) > 1.2) {
		return vec2(0.0);
	}
	float cx = clamp(x, -1.0, 1.0);
	float half_ = sqrt(max(1.0 - cx * cx, 0.0)) * mix(1.0, -1.0, float(layer));
	float ang = atan(half_, cx);
	float tail = fract((ang - TIME * speed - phase) / TAU); // 0 尾巴尖，1 头
	float on = smoothstep(1.0 - len, 1.0 - len * 0.35, tail) * (1.0 - smoothstep(0.95, 1.0, tail));
	float mid = mid0 + tilt * cx + r.y * half_;
	float w = wide * mix(0.35, 1.0, on) * (1.0 + 0.5 * abs(cx));
	float d = (p.y - mid) / w;
	float out_ = max(abs(x) - 1.0, 0.0) * r.x / 1.6;
	float streak = 0.55 + 0.60 * noise(vec2(ang * 2.5 - TIME * speed * 1.5, d * 3.0 + phase));
	return vec2((1.0 - smoothstep(0.65, 1.05, abs(d))) * on * streak * exp(-out_ * out_), d);
}

void fragment() {
	vec2 p = floor(UV * px) + 0.5;
	vec3 col = pale;
	float a = 0.0;
	if (layer == 2) {
		vec2 c = (p / px - 0.5) * 2.0;
		float r = length(c) / mix(0.35, 1.0, grow);
		float ang = atan(c.y, c.x);
		float n = noise(vec2(cos(ang), sin(ang)) * 2.2 + vec2(TIME * 0.5, seed)) - 0.5;
		// 圈里一层淡淡的底光
		over(col, a, deep, smoothstep(0.80, 0.30, r) * 0.24 + smoothstep(0.35, 0.74, r) * (1.0 - smoothstep(0.74, 0.92, r)) * 0.24);
		// 两道圈，一粗一细，各自亮一段暗一段地转
		float sweep = 0.55 + 0.45 * sin(ang - TIME * 1.7);
		float sweep2 = 0.55 + 0.45 * sin(ang + TIME * 1.2 + 2.0);
		float d1 = (r - 0.76 - n * 0.05) / mix(0.030, 0.060, sweep);
		float d2 = (r - 0.55 + n * 0.06) / mix(0.018, 0.034, sweep2);
		over(col, a, mix(deep, pale, 0.45), exp(-d1 * d1 * 0.22) * 0.42);
		over(col, a, pale, exp(-d1 * d1) * mix(0.55, 1.0, sweep));
		over(col, a, pale, exp(-d2 * d2) * mix(0.35, 0.85, sweep2));
		// 隔一阵往外荡一圈
		float g = fract(age * 0.42);
		float d3 = (r - mix(0.55, 0.97, g)) / 0.022;
		over(col, a, mix(deep, pale, 0.6), exp(-d3 * d3) * 0.55 * smoothstep(0.0, 0.25, g) * (1.0 - g));
		a *= 1.0 - smoothstep(0.93, 1.0, length(c));
	} else {
		p = vec2(p.x - px.x * 0.5, px.y - p.y); // 原点在脚下，y 朝上
		float front = float(layer);
		if (kind == 2) {
			vec2 b = ribbon(p, 34.0, -10.0, vec2(31.0, 8.0), 6.0, 3.0, 0.0, 0.62);
			over(col, a, mix(deep, pale, 0.55 + 0.45 * abs(b.y)), b.x * mix(0.88, 0.76, front));
			vec2 b2 = ribbon(p, 14.0, 5.0, vec2(26.0, 6.0), 2.2, 3.7, 2.4, 0.40);
			over(col, a, pale, b2.x * 0.60);
		} else if (kind == 3) {
			for (int i = 0; i < 2; i++) {
				float k = float(i);
				vec2 b = ribbon(p, 25.0 + 3.0 * sin(TIME * 0.9 + k * 3.0), mix(6.0, -6.0, k), vec2(29.0, 7.5), 4.6, 2.2, k * PI, 0.46);
				vec3 ink = mix(vec3(0.42, 0.68, 0.78), vec3(0.12, 0.30, 0.42), clamp(b.x, 0.0, 1.0));
				over(col, a, (i == 0) ? vec3(0.97, 1.0, 1.0) : ink, b.x * 0.82);
			}
		}
		// 漂上来的小东西：架招是菱晶，回血是叶片，轻身和太极只有几点光
		int count = (kind == 2 || kind == 3) ? 4 : (kind == 1 ? 9 : (kind == 7 ? 10 : 7));
		for (int i = 0; i < count; i++) {
			float k = float(i) + front * 23.0;
			float life = TIME * (0.30 + 0.16 * hash(vec2(k, 2.0))) * (kind == 7 ? 2.2 : 1.0) + hash(vec2(k, 5.0)) * 9.0;
			float n = floor(life);
			float g = life - n;
			float r1 = hash(vec2(k + 0.5, n * 0.37 + seed));
			float r2 = hash(vec2(k + 3.5, n * 0.61 + seed));
			float s = (i % 2 == 0) ? -1.0 : 1.0;
			vec2 at = vec2(s * mix(17.0, 37.0, r1) + 2.5 * sin(life * 5.0 + k), mix(3.0, 26.0, r2) + 46.0 * g);
			float show = smoothstep(0.0, 0.15, g) * (1.0 - smoothstep(0.6, 1.0, g));
			vec2 d = p - at;
			if (kind == 0) {
				float size = mix(3.6, 7.6, hash(vec2(k, n + 8.0))) * mix(1.0, 0.75, g);
				float e = abs(d.x) / (size * 0.78) + abs(d.y) / size;
				float in_ = 1.0 - smoothstep(0.88, 1.10, e);
				vec3 face = mix(deep, vec3(1.0, 0.99, 0.93), clamp(0.72 - 0.30 * sign(d.x) + 0.06 * d.y, 0.0, 1.0));
				over(col, a, deep, exp(-e * e * 0.7) * 0.28 * show);
				over(col, a, face, in_ * 0.92 * show);
			} else if (kind == 1 && i < 6) {
				float turn = life * 3.0 + k * 1.7;
				vec2 q = vec2(d.x * cos(turn) + d.y * sin(turn), d.y * cos(turn) - d.x * sin(turn));
				float size = mix(3.2, 5.2, hash(vec2(k, n + 8.0)));
				float along = clamp(abs(q.x) / size, 0.0, 1.0);
				float e = abs(q.y) / (size * 0.42 * (1.0 - along * along) + 0.05);
				float in_ = (1.0 - smoothstep(0.75, 1.25, e)) * step(abs(q.x), size);
				over(col, a, deep, exp(-dot(d, d) / (size * size)) * 0.30 * show);
				over(col, a, mix(deep, pale, clamp(0.75 + 0.35 * sign(q.y), 0.0, 1.0)), in_ * 0.92 * show);
			} else if (kind == 4) {
				float tall = mix(6.0, 10.0, hash(vec2(k, n + 8.0)));
				float blade = abs(d.x) / 1.5 + abs(d.y) / tall; // 剑身
				float guard = max(abs(d.x) / 2.6, abs(d.y + tall * 0.55) / 0.8); // 护手
				over(col, a, deep, exp(-d.x * d.x / 9.0 - d.y * d.y / (tall * tall * 0.6)) * 0.34 * show);
				over(col, a, mix(pale, deep, 0.35 * step(0.0, d.x)), (1.0 - smoothstep(0.80, 1.25, min(blade, guard))) * 0.95 * show);
			} else if (kind == 5) {
				float size = mix(2.0, 8.5, g) * mix(0.8, 1.2, hash(vec2(k, n + 8.0)));
				float e = (length(d * vec2(1.0, 1.35)) - size) / mix(1.3, 0.8, g);
				over(col, a, mix(deep, pale, 0.35 + 0.65 * (1.0 - g)), exp(-e * e) * (0.45 + 0.55 * noise(d * 0.35 + k)) * show);
			} else if (kind == 6) {
				float size = mix(3.0, 5.6, hash(vec2(k, n + 8.0)));
				float e = abs(d.y + abs(d.x) * 0.85 - size * 0.4) / 1.5;
				float in_ = (1.0 - smoothstep(0.65, 1.20, e)) * (1.0 - smoothstep(size - 0.6, size + 0.6, abs(d.x)));
				over(col, a, deep, exp(-dot(d, d) / (size * size)) * 0.30 * show);
				over(col, a, pale, in_ * 0.95 * show);
			} else if (kind == 7) {
				vec2 e = vec2(d.x + sin(d.y * 0.6 + life * 9.0) * 0.8, d.y < 0.0 ? d.y * 0.32 : d.y * 0.9);
				float in_ = exp(-dot(e, e) / 2.6);
				over(col, a, mix(deep, pale, smoothstep(0.35, 0.9, in_)), smoothstep(0.08, 0.6, in_) * 0.95 * show);
			} else {
				over(col, a, pale, exp(-dot(d, d) / 1.9) * 0.9 * show);
			}
		}
		a *= smoothstep(px.x * 0.5, px.x * 0.5 - 5.0, abs(p.x)) * smoothstep(-0.5, 2.5, p.y) * smoothstep(0.0, 0.6, grow);
	}
	ALBEDO = pow(col, vec3(2.2)); // 上面写的是屏幕上看到的颜色
	ALPHA = a * strength;
	if (ALPHA < 0.01) {
		discard;
	}
}
