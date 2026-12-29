shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// 斗气（看板 #136）：一个气球把人整个裹住，边上烧着往上蹿，一闪一闪。
// 颜色、花纹、闪动的节奏都从 qi_orb_fx.gd 的样式表里来。layer：0 身后，1 身前，2 贴地。

uniform int layer = 1;
uniform vec2 px = vec2(128.0, 128.0);
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float flash : hint_range(0.0, 1.0) = 1.0; // 这一刻闪到多亮，节奏在脚本里算
uniform float seed = 0.0;
uniform int pattern = 0; // 0 火舌 1 两股对绕的旋流
uniform float flow = 1.0; // 花纹走多快
uniform float lick = 1.0; // 边上的火苗蹿多高
uniform vec3 core = vec3(1.0, 0.95, 0.75);
uniform vec3 mid = vec3(1.0, 0.62, 0.22);
uniform vec3 edge = vec3(0.86, 0.24, 0.10);
uniform vec3 second = vec3(0.86, 0.24, 0.10); // 旋流的另一股

uniform float radius = 42.0; // 球多大（像素），按人的个头定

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
		at.xyz += fwd * mix(-0.12, 0.16, float(layer));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(fwd, 0.0), at);
	}
}

void over(inout vec3 col, inout float a, vec3 c, float b) {
	float sum = a + b * (1.0 - a);
	col = mix(col, c, b / max(sum, 0.001));
	a = sum;
}

void fragment() {
	vec2 p = floor(UV * px) + 0.5;
	vec3 col = mid;
	float a = 0.0;
	float t = TIME * flow + seed;
	if (layer == 2) {
		float r = length((p / px - 0.5) * 2.0);
		float n = fbm(p * 0.07 + vec2(t * 0.4, -t * 0.3)) - 0.5;
		over(col, a, edge, smoothstep(0.95, 0.35, r + n * 0.3) * mix(0.16, 0.42, flash));
		float d = (r - 0.66 - n * 0.10) / 0.055;
		over(col, a, mix(mid, core, flash), exp(-d * d) * mix(0.18, 0.62, flash));
	} else {
		p = vec2(p.x - px.x * 0.5, px.y - p.y); // 原点在脚下，y 朝上
		float front = float(layer);
		vec2 c = (p - vec2(0.0, radius * 0.88)) / radius;
		// 球边不是死圆：顶上往上蹿，底下收着
		float up = clamp(c.y * 0.6 + 0.4, 0.0, 1.0);
		float wave = fbm(vec2(c.x * 2.4 + seed, c.y * 1.5 - t * 1.7));
		float tongue = noise(vec2(c.x * 7.0 + (wave - 0.5) * 2.5 + seed, c.y * 2.2 - t * 3.0)); // 细一层的火苗
		float r = length(c) - ((wave - 0.42) * 0.55 + (tongue - 0.40) * 0.30) * mix(0.16, lick, up) * mix(0.75, 1.1, flash);
		float inside = clamp(1.0 - r * r, 0.0, 1.0);
		float z = sqrt(inside);
		// 花纹铺在球面上，前后两半各走各的
		float side = mix(-1.0, 1.0, front);
		float lon = atan(c.x, max(z, 0.02)) * side;
		float lat = asin(clamp(c.y, -1.0, 1.0));
		float f = 0.0;
		float who = 0.0;
		if (pattern == 0) {
			vec2 q = vec2(lon * 2.0 + (fbm(vec2(lon * 1.5, lat * 1.5 - t * 0.8)) - 0.5) * 2.2, lat * 1.25 - t * 1.5 + front * 9.0);
			float ridge = 1.0 - abs(noise(q * vec2(1.5, 0.9)) * 2.0 - 1.0);
			f = pow(ridge, 3.0) * (0.45 + 0.85 * fbm(q * 2.3));
		} else {
			float bend = lon + lat * 1.5 + (fbm(vec2(lon * 1.2, lat * 1.8) + t * 0.25) - 0.5) * 1.5 - t * 1.25 + (1.0 - front) * PI;
			float band = sin(bend * 2.0);
			f = pow(abs(band), 2.2) * (0.35 + 0.90 * smoothstep(0.25, 0.75, fbm(vec2(bend * 1.6, lat * 5.0 - lon * 1.5))));
			who = step(band, 0.0);
		}
		float burn = clamp(lick, 0.0, 1.0); // 越像火，边越厚越碎
		float rim = exp(-pow((r - 0.93) / (r > 0.93 ? 0.085 : mix(0.085, 0.20, burn)), 2.0)); // 球边最亮
		rim *= mix(1.0, 0.30 + 1.0 * smoothstep(0.25, 0.75, tongue), burn);
		float glow = exp(-pow((r - 0.90) / 0.26, 2.0));
		float body = smoothstep(1.02, 0.86, r);
		float clear = mix(0.42, 1.0, smoothstep(0.30, 0.85, r)); // 中间让出来，看得见人
		vec3 tone = mix(mid, second, who);
		over(col, a, mix(edge, second, who * 0.5), glow * mix(0.16, 0.46, flash));
		over(col, a, edge, body * mix(0.05, 0.15, flash));
		over(col, a, mix(tone, core, smoothstep(0.55, 1.1, f + flash * 0.35) * (1.0 - who * 0.7)), smoothstep(0.12, 0.85, f) * body * clear * mix(0.26, 0.74, flash) * mix(1.0, 0.72, front) * (1.0 + 0.45 * who));
		over(col, a, mix(mix(edge, tone, 0.6), core, flash * smoothstep(0.35, 0.95, rim)), rim * mix(0.28, 0.90, flash) * (0.55 + 0.6 * wave));
		// 顶上脱开的火星
		float spark = smoothstep(0.80, 0.93, noise(vec2(p.x * 0.55 + seed, p.y * 0.20 - t * 3.2))) * smoothstep(1.00, 1.08, r) * smoothstep(1.50, 1.12, r) * up;
		over(col, a, mix(mid, core, 0.35), spark * 0.85 * lick * mix(0.4, 1.0, flash));
		a *= smoothstep(-0.5, 5.0, p.y) * smoothstep(px.x * 0.5, px.x * 0.5 - 7.0, abs(p.x)) * smoothstep(px.y, px.y - 10.0, p.y);
	}
	ALBEDO = pow(col, vec3(2.2)); // 上面写的是屏幕上看到的颜色
	ALPHA = a * strength;
	if (ALPHA < 0.01) {
		discard;
	}
}
