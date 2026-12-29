shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// 斗气（看板 #136）：一层薄薄的气泡把人罩住，下半截没进地里。只有一圈细亮边和几缕流光，平时很淡，隔一会儿亮一下。
// 人和地面都要看得清，所以里面大半是空的。颜色、花纹、节奏都从 qi_orb_fx.gd 的样式表里来。layer：0 身后，1 身前，2 贴地。

uniform int layer = 1;
uniform vec2 px = vec2(128.0, 128.0);
uniform float strength : hint_range(0.0, 1.0) = 1.0; // 已经乘上了这一刻的闪动
uniform float flash : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;
uniform int pattern = 0; // 0 往上飘的火丝 1 两股对绕的长丝
uniform float flow = 1.0; // 花纹走多快
uniform float radius = 50.0; // 球多大（像素），按人的个头定
uniform float heart = 36.0; // 球心离脚多高
uniform vec3 light = vec3(1.0, 0.97, 0.82); // 亮边、流光
uniform vec3 film = vec3(0.95, 0.82, 0.46); // 薄膜
uniform vec3 second = vec3(0.95, 0.82, 0.46); // 另一股丝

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

void fragment() {
	vec2 p = floor(UV * px) + 0.5;
	vec3 col = film;
	float a = 0.0;
	float t = TIME * flow + seed;
	if (layer == 2) {
		// 气泡和地面相交的那一圈
		vec2 c = (p - px * 0.5) / sqrt(radius * radius - heart * heart);
		float r = length(c);
		float ang = atan(c.y, c.x);
		over(col, a, film, smoothstep(1.02, 0.96, r) * mix(0.02, 0.12, smoothstep(0.4, 1.0, r)));
		over(col, a, light, exp(-pow((r - 0.98) / 0.028, 2.0)) * (0.25 + 0.55 * noise(vec2(cos(ang), sin(ang)) * 2.0 + t * 0.4)));
	} else {
		p = vec2(p.x - px.x * 0.5, px.y - p.y); // 原点在脚下，y 朝上
		float front = float(layer);
		vec2 c = (p - vec2(0.0, heart)) / (radius * mix(0.93, 1.0, front)); // 身后那层离镜头远，画面上偏高，收小一点才不冒出去
		float around = atan(c.y, c.x);
		float r = length(c) + (noise(vec2(cos(around), sin(around)) * 1.8 + vec2(seed, t * 0.5)) - 0.5) * 0.035; // 边微微晃
		float z = sqrt(clamp(1.0 - r * r, 0.0, 1.0));
		float body = smoothstep(1.02, 0.97, r);
		float lon = atan(c.x, max(z, 0.05)) * mix(-1.0, 1.0, front);
		float lat = asin(clamp(c.y, -1.0, 1.0));
		// 越靠边越厚，中间几乎没有
		over(col, a, film, front * body * (0.02 + 0.42 * pow(1.0 - z, 2.2)));
		float outer = mix(0.35, 1.0, smoothstep(0.35, 0.85, r)); // 人脸前面的丝更淡
		if (pattern == 0) {
			vec2 q = vec2(lon * 2.3 + sin(lat * 3.0 + t * 0.7) * 0.35, lat * 1.0 - t * 0.75 + front * 9.0);
			float f = thread(q, 0.86, 0.50) + 0.6 * thread(q * 1.7 + 5.0, 0.88, 0.56);
			over(col, a, light, clamp(f, 0.0, 1.0) * body * outer * 0.80);
		} else {
			float bend = lon + lat * 1.25 + (noise(vec2(lon * 1.2, lat * 1.5 + t * 0.2)) - 0.5) * 0.9 - t * 0.9 + (1.0 - front) * PI;
			float band = sin(bend);
			float f = smoothstep(0.982, 1.0, abs(band)) * smoothstep(0.30, 0.62, noise(vec2(lat * 2.4 + t * 0.5, sign(band) * 3.0 + seed)));
			float fine = thread(vec2(bend * 2.0, lat * 1.1), 0.90, 0.58);
			over(col, a, (band > 0.0) ? light : second, f * body * outer * 0.78);
			over(col, a, light, fine * body * outer * 0.40);
		}
		// 细亮边，一段亮一段暗。只画在身前那层，两层都画会叠成双线
		float seg = 0.30 + 0.70 * smoothstep(0.25, 0.75, noise(vec2(cos(around), sin(around)) * 2.2 + vec2(t * 0.6, seed)));
		over(col, a, light, exp(-pow((r - 0.985) / 0.018, 2.0)) * seg * front);
		a *= step(0.0, p.y) * (front > 0.5 ? 0.88 : 1.0);
	}
	ALBEDO = pow(col, vec3(2.2)) * (1.0 + 0.35 * flash); // 上面写的是屏幕上看到的颜色
	ALPHA = a * strength;
	if (ALPHA < 0.006) {
		discard;
	}
}
