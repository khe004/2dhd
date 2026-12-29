// 屋檐图（看板 #124），由 scripts/roof_map.gd 扫场景算出来，AtmosphereSystem 换图、进出战斗时换掉。
// 贴图里是每一格最高的屋顶高度；roof_rect = 左上角 xz、长宽（米），长宽是 0 就是这张图没有屋顶。

global uniform sampler2D roof_map : filter_nearest, repeat_disable;
global uniform vec4 roof_rect;
global uniform float snow_floor; // 比这低的地方在水里或贴着水，不积雪

float under_roof(vec3 wp) {
	if (roof_rect.z <= 0.0) {
		return 0.0;
	}
	// 按像素错开一点，檐下的雪边是碎的，不是一条直线
	vec2 q = floor(wp.xz / 0.07);
	vec2 jitter = fract(sin(vec2(dot(q, vec2(127.1, 311.7)), dot(q, vec2(269.5, 183.3)))) * 43758.5453) - 0.5;
	vec2 uv = (wp.xz + jitter * 0.22 - roof_rect.xy) / roof_rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x >= 1.0 || uv.y >= 1.0) {
		return 0.0;
	}
	return step(wp.y + 0.45, textureLod(roof_map, uv, 0.0).r);
}

float _patch_hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 23758.5453);
}

// 0 到 1，一团一团的，边缘落在像素格上。街面用它露出石板
float patch_noise(vec2 p) {
	p = floor(p / 0.0525) * 0.0525;
	float sum = 0.0;
	float amp = 0.62;
	p *= 0.85;
	for (int i = 0; i < 3; i++) {
		vec2 c = floor(p);
		vec2 f = smoothstep(0.0, 1.0, p - c);
		sum += amp * mix(mix(_patch_hash(c), _patch_hash(c + vec2(1.0, 0.0)), f.x), mix(_patch_hash(c + vec2(0.0, 1.0)), _patch_hash(c + vec2(1.0, 1.0)), f.x), f.y);
		amp *= 0.42;
		p = p * 3.1 + 7.7;
	}
	return sum;
}
