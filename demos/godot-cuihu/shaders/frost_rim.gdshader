shader_type spatial;
render_mode cull_disabled;

// 擂台边的霜：按像素颗粒取样，离边越近越密，往里碎成一粒一粒
uniform vec2 half_size = vec2(8.0, 6.0);
uniform float pixel = 0.0175;
uniform float width = 2.1;

varying vec3 local_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 cell = floor(local_pos.xz / pixel);
	vec2 p = (cell + 0.5) * pixel;
	vec2 edge = half_size - abs(p);
	float d = min(edge.x, edge.y);
	float reach = width * (0.35 + 0.9 * noise(p * 1.3));
	float cover = 1.0 - smoothstep(0.0, reach, d);
	float grain = 0.55 * noise(p * 9.0) + 0.45 * hash(cell);
	if (cover < grain) {
		discard;
	}
	float shade = floor((0.5 * noise(p * 5.0) + 0.5 * hash(cell + 7.0)) * 3.0) / 3.0;
	ALBEDO = mix(vec3(0.60, 0.71, 0.82), vec3(0.90, 0.95, 0.98), shade);
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
}
