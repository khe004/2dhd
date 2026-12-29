shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// 斗气（看板 #136）：一层薄薄的气泡把人罩住，下半截没进地里。只有一圈细亮边和几缕流光，平时很淡，隔一会儿亮一下。
// 几种叠在一起也还是一个球：各种花纹轮流亮，再有几根气丝窜到球外。
// 人和地面都要看得清，所以里面大半是空的。颜色、花纹、节奏都从 qi_orb_fx.gd 的样式表里来。layer：0 身后，1 身前，2 贴地。

uniform int layer = 1;
uniform vec2 px = vec2(128.0, 128.0);
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;
uniform float radius = 50.0; // 球多大（像素），按人的个头定
uniform float heart = 36.0; // 球心离脚多高
// 一个球里最多叠三种，每种一格：花纹、颜色、走多快、这一刻多亮。球壳和亮边只有一个，颜色跟着正亮的那种走。
const int SLOTS = 3;
uniform int count = 1;
uniform int pattern[SLOTS]; // 0 往上飘的火丝 1 两股对绕的长丝
uniform vec3 light[SLOTS]; // 亮边、流光
uniform vec3 film[SLOTS]; // 薄膜
uniform vec3 second[SLOTS]; // 另一股丝
uniform float flow[SLOTS];
uniform float lit[SLOTS];
uniform float shell = 1.0; // 球壳这一刻多亮
uniform float stray = 0.0; // 窜出球外的气丝有多少，叠了几种才有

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
		at.xyz += fwd * mix(-0.05, 0.12, float(layer));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(fwd, 0.0), at);
	}
}

void over(inout vec3 col, inout float a, vec3 c, float b) {
	float sum = a + b * (1.0 - a);
	col = mix(col, c, b / max(sum, 0.001));
	a = sum;
}

// 一根细丝：噪声等值线上的一条窄边，断断续续
float thread(vec2 q, float thin, float gaps) {
	float ridge = 1.0 - abs(noise(q) * 2.0 - 1.0);
	return smoothstep(thin, 1.0, ridge) * smoothstep(gaps, gaps + 0.22, noise(q * vec2(0.9, 0.7) + 13.0));
}

// 窜出球外的气丝：从球边冒出来，弯弯曲曲往外甩一下就散。返回 x 亮度，y 是哪一种的颜色
vec2 strays(vec2 c, float t) {
	float r = length(c);
	if (r < 0.96 || r > 1.75) {
		return vec2(0.0);
	}
	float around = atan(c.y, c.x);
	float best = 0.0;
	float who = 0.0;
	for (int i = 0; i < 4; i++) {
		float k = float(i);
		float life = t * (0.55 + 0.22 * hash(vec2(k, 3.0))) + hash(vec2(k, 8.0)) * 6.0;
		float n = floor(life);
		float g = (life - n) / 0.42; // 一轮里只有前四成看得见
		if (g > 1.0) {
			continue;
		}
		float from = mix(-0.35, PI + 0.35, hash(vec2(k + 0.3, n + seed))); // 多半从上半边窜
		float reach = mix(0.25, 0.62, hash(vec2(k + 0.7, n + seed)));
		float out_ = (r - 1.0) / reach;
		float bend = (noise(vec2(out_ * 3.2 - g * 1.5, k * 9.0 + n)) - 0.5) * 0.60 + (noise(vec2(out_ * 8.0, k * 5.0 + n)) - 0.5) * 0.10;
		float off = around - from - bend * out_;
		off = atan(sin(off), cos(off)) * r * radius; // 离丝多少像素
		float head = smoothstep(0.0, 0.45, g) * 1.15;
		float on = (1.0 - smoothstep(head - 0.25, head, out_)) * smoothstep(g * g * 1.1 - 0.35, g * g * 1.1, out_ + 0.02) * (1.0 - g * g);
		float f = exp(-off * off / mix(2.2, 0.8, clamp(out_, 0.0, 1.0))) * on;
		if (f > best) {
			best = f;
			who = mod(k + n, float(count));
		}
	}
	return vec2(best, who);
}

void fragment() {
	vec2 p = floor(UV * px) + 0.5;
	vec3 rim = vec3(0.0); // 亮边的颜色：几种按这一刻的亮度混
	vec3 skin = vec3(0.0);
	float sum = 0.0;
	for (int i = 0; i < count; i++) {
		float w = lit[i] * lit[i] + 0.01;
		rim += light[i] * w;
		skin += film[i] * w;
		sum += w;
	}
	rim /= sum;
	skin /= sum;
	vec3 col = skin;
	float a = 0.0;
	float t = TIME + seed;
	if (layer == 2) {
		// 脚下只留一点散开的光，不画圈，画了圈就像蛋杯
		float r = length((p - px * 0.5) / (radius * 0.95));
		over(col, a, skin, smoothstep(1.0, 0.1, r) * 0.22 * (0.5 + 0.5 * noise(p * 0.07 + t * 0.5)));
		a *= shell;
	} else {
		p = vec2(p.x - px.x * 0.5, px.y - p.y); // 原点在脚下，y 朝上
		float front = float(layer);
		vec2 c = (p - vec2(0.0, heart)) / (radius * mix(0.93, 1.0, front)); // 身后那层离镜头远，画面上偏高，收小一点才不冒出去
		float around = atan(c.y, c.x);
		float r = length(c) + (noise(vec2(cos(around), sin(around)) * 1.8 + vec2(seed, t * 0.6)) - 0.5) * 0.10; // 边微微晃
		float z = sqrt(clamp(1.0 - r * r, 0.0, 1.0));
		float body = smoothstep(1.02, 0.86, r);
		float lon = atan(c.x, max(z, 0.05)) * mix(-1.0, 1.0, front);
		float lat = asin(clamp(c.y, -1.0, 1.0));
		// 越靠边越厚，中间几乎没有
		over(col, a, skin, front * shell * body * (0.03 + 0.16 * (1.0 - z)));
		float outer = mix(0.35, 1.0, smoothstep(0.30, 0.75, r)); // 人脸前面的丝更淡
		for (int i = 0; i < count; i++) {
			float s = t * flow[i] + float(i) * 17.0;
			float on = body * outer * lit[i];
			if (pattern[i] == 0) {
				vec2 q = vec2(lon * 2.3 + sin(lat * 3.0 + s * 0.7) * 0.35, lat * 1.0 - s * 0.75 + front * 9.0);
				float f = thread(q, 0.86, 0.50) + 0.6 * thread(q * 1.7 + 5.0, 0.88, 0.56);
				over(col, a, film[i], thread(q, 0.30, 0.42) * on * 0.50); // 丝旁边带着一团气，气才是主角
				over(col, a, light[i], clamp(f, 0.0, 1.0) * on * 0.80);
			} else {
				float bend = lon + lat * 1.25 + (noise(vec2(lon * 1.2, lat * 1.5 + s * 0.2)) - 0.5) * 0.9 - s * 0.9 + (1.0 - front) * PI;
				float band = sin(bend);
				float gaps = smoothstep(0.30, 0.62, noise(vec2(lat * 2.4 + s * 0.5, sign(band) * 3.0 + seed)));
				vec3 tone = (band > 0.0) ? light[i] : second[i];
				over(col, a, tone, smoothstep(0.72, 1.0, abs(band)) * gaps * on * 0.32);
				over(col, a, tone, smoothstep(0.982, 1.0, abs(band)) * gaps * on * 0.78);
				over(col, a, light[i], thread(vec2(bend * 2.0, lat * 1.1), 0.90, 0.58) * on * 0.40);
			}
		}
		// 亮边只有断开的几段弧，慢慢游走，有粗有细。连成一整圈匀线就像蛋壳。只画在身前那层，两层都画会叠成双线
		float arc = noise(vec2(cos(around), sin(around)) * 1.5 + vec2(t * 0.45, seed - t * 0.3));
		float seg = smoothstep(0.50, 0.78, arc);
		over(col, a, rim, exp(-pow((r - 0.975) / mix(0.012, 0.024, seg), 2.0)) * seg * 0.75 * front * shell);
		if (stray > 0.0 && front > 0.5) {
			vec2 f = strays(c, t);
			over(col, a, light[int(f.y)], f.x * 0.95 * stray);
		}
		a *= smoothstep(0.0, 14.0, p.y) * (front > 0.5 ? 0.88 : 1.0);
	}
	ALBEDO = pow(col, vec3(2.2)) * (1.0 + 0.35 * shell); // 上面写的是屏幕上看到的颜色
	ALPHA = a * strength;
	if (ALPHA < 0.006) {
		discard;
	}
}
