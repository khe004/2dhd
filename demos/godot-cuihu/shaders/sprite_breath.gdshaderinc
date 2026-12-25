// 站着不动时的呼吸（任务 #98）：脚踩住不动，胸口以上按整像素起伏，头发、袖子、佩剑这些外侧的东西晚半拍。
// 只挪取样位置，不用另画帧，所以什么精灵表都能用。由 scripts/sprite_breath.gd 设置。
uniform float breath_px = 0.0; // 起伏几个像素，0 就是不呼吸
uniform float breath_k = 1.0; // 幅度几成，刚站定时从 0 长到 1
uniform float breath_sway_px = 0.0; // 左右晃几个像素（蛇抬着的脖子）
uniform float breath_body_px = 74.0; // 从脚底到头顶多高
uniform float breath_rate = 2.8; // 弧度每秒
uniform float breath_offset = 0.0; // 各人错开

vec2 breathe(vec2 cell_uv, vec2 cell_px) {
	if (breath_px <= 0.0) {
		return cell_uv;
	}
	vec2 px = cell_uv * cell_px;
	float u = (cell_px.y - 3.0 - px.y) / breath_body_px; // 脚底 0，头顶 1
	float t = TIME * breath_rate + breath_offset - u * 0.5 - abs(px.x / cell_px.x - 0.5) * 2.4;
	float lift = floor(breath_px * smoothstep(0.26, 0.60, u) * (0.5 - 0.5 * cos(t)) + 0.5);
	float sway = floor(breath_sway_px * breath_k * smoothstep(0.30, 1.0, u) * sin(TIME * breath_rate * 0.5 + breath_offset - u * 1.2) + 0.5);
	return clamp((px + vec2(sway, lift)) / cell_px, vec2(0.0005), vec2(0.9995));
}
