shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// 斗气（看板 #136）：一层薄薄的气泡把人罩住，画面上始终是正圆。只有一圈有明有暗的细亮边和几缕流光，平时很淡，隔一会儿亮一下。
// 几种叠在一起也还是一个球：各种花纹轮流亮，再有几根气丝窜到球外。
// 人和地面都要看得清，所以里面大半是空的。颜色、花纹、节奏都从 qi_orb_fx.gd 的样式表里来。layer：0 身后，1 身前，2 贴地。

uniform int layer = 1;
uniform vec2 px = vec2(128.0, 128.0);
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;
uniform float grain = 0.0175; // 一个像素多少米
uniform float radius = 50.0; // 球多大（像素），按人的个头定
uniform float heart = 36.0; // 球心离脚多高
// 一个球里最多叠三种，每种一格：花纹、颜色、走多快、这一刻多亮。球壳和亮边只有一个，颜色跟着正亮的那种走。
const int SLOTS = 3;
uniform int count = 1;
uniform int pattern[SLOTS]; // 0 往上飘的火丝 1 两股对绕的长丝 2 归元：一层白气从外往里收 3 太极：黑白两股气慢慢转 4 无极：亮环从身边往外荡
uniform vec3 light[SLOTS]; // 亮边、流光
uniform vec3 film[SLOTS]; // 薄膜
uniform vec3 second[SLOTS]; // 另一股丝
uniform float flow[SLOTS];
uniform float lit[SLOTS];
uniform int motion[SLOTS]; // 0 原地闪动 1 亮光在球面上左右、上下游走
uniform float roam[SLOTS]; // 游走多快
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
		// 整片正对镜头，镜头怎么俯仰画面上都是正圆。身前那层往镜头挪近（按比例缩小，画面上大小位置不变），球底才不会被地面切平；
		// 身后那层往远处推，不然片子斜着，下半截会压到腿上
		vec3 at = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
		float k = 1.0 - radius * grain * mix(-1.0, 0.9, float(layer)) / max(-at.z, 0.1);
		MODELVIEW_MATRIX = mat4(vec4(k, 0.0, 0.0, 0.0), vec4(0.0, k, 0.0, 0.0), vec4(0.0, 0.0, k, 0.0), vec4(at * k, 1.0));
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

// 亮光走到脸前时淡一些，不然脸会被盖白
float face_dim(vec2 c) {
	return 1.0 - 0.70 * smoothstep(0.52, 0.22, length((c - vec2(0.0, 0.42)) * vec2(1.0, 1.1)));
}

// 游走的亮光这一处有多亮：一团光在朝着我们的这一面左右来回、上下起伏，后面拖一条渐暗的尾巴。不绕到背后，绕过去就看不见了
float wander(vec3 at, float t) {
	float best = 0.0;
	for (int k = 0; k < 5; k++) {
		float when = t - float(k) * 0.17;
		float el = 0.95 * sin(when * 1.37);
		float az = 1.35 * sin(when);
		vec3 to = vec3(sin(az) * cos(el), sin(el), cos(az) * cos(el));
		float near = smoothstep(0.60 + 0.06 * float(k), 0.97, dot(at, to));
		best = max(best, near * (1.0 - 0.18 * float(k)));
	}
	return best;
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
		p = vec2(p.x - px.x * 0.5, px.y * 0.5 - p.y); // 原点在球心，y 朝上
		float front = float(layer);
		vec2 c = p / radius;
		float around = atan(c.y, c.x);
		float r = length(c); // 外形就是正圆，不晃，晃了就不圆
		float z = sqrt(clamp(1.0 - r * r, 0.0, 1.0));
		vec3 at = vec3(c, z * mix(-1.0, 1.0, front));
		float body = smoothstep(1.0, 0.90, r);
		float lon = atan(c.x, max(z, 0.05)) * mix(-1.0, 1.0, front);
		float lat = asin(clamp(c.y, -1.0, 1.0));
		float edge = 0.0; // 亮边这一处有多亮
		// 越靠边越厚，中间几乎没有
		over(col, a, skin, front * shell * body * (0.02 + 0.12 * (1.0 - z)));
		float outer = mix(0.35, 1.0, smoothstep(0.30, 0.75, r)); // 人脸前面的丝更淡
		for (int i = 0; i < count; i++) {
			float s = t * flow[i] + float(i) * 17.0;
			float here = 1.0;
			if (motion[i] == 1) {
				here = wander(at, t * roam[i] + float(i) * 2.1);
				// 光里要有一缕一缕的丝，不然就是一团雾
				vec2 q = vec2(lon * 1.1 + lat * 1.3 - s * 0.9, lat * 4.2 - lon * 1.6 + front * 7.0);
				float wisp = smoothstep(0.38, 0.72, noise(q + (noise(q * 0.7 + 3.0) - 0.5) * 1.4));
				over(col, a, film[i], here * body * lit[i] * outer * mix(0.22, 0.62, wisp));
				over(col, a, light[i], here * body * lit[i] * outer * thread(q * 0.9, 0.68, 0.18) * 0.95);
				here = 0.10 + 0.90 * here;
			}
			edge = max(edge, lit[i] * here);
			float on = body * outer * lit[i] * here;
			if (pattern[i] == 2) {
				// 一圈圈淡白的气往里收，越靠边越厚
				float w = r + (noise(c * 2.6 + vec2(0.0, s * 0.25)) - 0.5) * 0.34;
				float ring = 0.5 + 0.5 * sin(w * 15.0 + s * 1.5);
				float soft = smoothstep(0.25, 0.95, r) * body;
				over(col, a, film[i], soft * lit[i] * front * (0.10 + 0.24 * ring * ring));
				over(col, a, light[i], smoothstep(0.80, 1.0, ring) * smoothstep(0.35, 0.65, noise(c * 3.1 + vec2(s * 0.2, 5.0))) * soft * lit[i] * front * 0.55);
			} else if (pattern[i] == 3) {
				// 黑白两股气：转着的两条弯臂，一白一墨，头粗尾细，中间空着不挡人
				float turn = around + s * 0.55 + (1.0 - r) * 2.3 + (noise(c * 2.2 + s * 0.15) - 0.5) * 0.55;
				float gap = smoothstep(0.34, 0.62, r) * body;
				for (int k = 0; k < 2; k++) {
					float at_ = fract((turn + float(k) * PI) / TAU); // 0 是头，往后是尾
					float mid = mix(0.80, 0.62, at_ * 1.6);
					float wide = mix((k == 0) ? 0.17 : 0.21, 0.04, clamp(at_ * 1.9, 0.0, 1.0));
					float arm = smoothstep(wide, wide * 0.25, abs(r - mid)) * smoothstep(0.0, 0.05, at_) * smoothstep(0.55, 0.30, at_);
					arm *= mix((k == 0) ? 0.45 : 0.75, 1.0, noise(vec2(at_ * 16.0 - s, r * 9.0 + float(k) * 7.0)));
					over(col, a, (k == 0) ? light[i] : second[i], arm * gap * lit[i] * front * ((k == 0) ? 0.76 : 1.0));
				}
			} else if (pattern[i] == 4) {
				// 亮环从球边往外荡，荡出去就散；身边一圈是震得到的地方
				for (int k = 0; k < 2; k++) {
					float g = fract(s * 0.42 + float(k) * 0.5);
					float to = mix(0.86, 1.52, sqrt(g)) + (noise(vec2(cos(around), sin(around)) * 2.4 + vec2(s * 0.6, float(k) * 5.0)) - 0.5) * 0.10;
					float d = (r - to) / mix(0.030, 0.075, g);
					float broken = smoothstep(0.30, 0.62, noise(vec2(cos(around), sin(around)) * 3.4 + vec2(s * 0.3, float(k) * 3.0)));
					float ring = exp(-d * d) * (1.0 - g) * smoothstep(0.0, 0.12, g) * mix(0.25, 1.0, broken);
					over(col, a, light[i], ring * lit[i] * front * 0.85);
					over(col, a, film[i], smoothstep(to - 0.22, to, r) * smoothstep(to + 0.02, to, r) * (1.0 - g) * lit[i] * front * 0.20);
				}
			} else if (pattern[i] == 0) {
				vec2 q = vec2(lon * 2.3 + sin(lat * 3.0 + s * 0.7) * 0.35, lat * 1.0 - s * 0.75 + front * 9.0);
				float f = thread(q, 0.86, 0.50) + 0.6 * thread(q * 1.7 + 5.0, 0.88, 0.56);
				over(col, a, film[i], thread(q, 0.30, 0.42) * on * 0.36); // 丝旁边带着一团气，气才是主角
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
		// 亮边整圈都连着，暗处也留一点底，这样才读得出是个圆；上面有几段更亮更粗的慢慢走，粗细均匀的话就像蛋壳。
		// 只画在身前那层，两层都画会叠成双线
		float arc = noise(vec2(cos(around), sin(around)) * 1.3 + vec2(t * 0.45, seed - t * 0.3));
		float seg = smoothstep(0.32, 0.74, arc);
		float line = exp(-pow((r - 0.965) / mix(0.013, 0.024, seg), 2.0));
		over(col, a, rim, line * (0.11 + edge * mix(0.16, 0.72, seg)) * front);
		over(col, a, skin, smoothstep(0.80, 0.97, r) * smoothstep(1.0, 0.96, r) * (0.05 + 0.20 * edge) * front);
		if (stray > 0.0 && front > 0.5) {
			vec2 f = strays(c, t);
			over(col, a, light[int(f.y)], f.x * 0.95 * stray);
		}
		a *= front > 0.5 ? 0.88 * face_dim(c) : smoothstep(-0.45, 0.05, c.y); // 身后那层的下半截会插进地里，先淡掉，免得切出一道横线
	}
	ALBEDO = pow(col, vec3(2.2)) * (1.0 + 0.35 * shell); // 上面写的是屏幕上看到的颜色
	ALPHA = a * strength;
	if (ALPHA < 0.006) {
		discard;
	}
}
