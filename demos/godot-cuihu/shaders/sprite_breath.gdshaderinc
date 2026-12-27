// 站着不动时的呼吸（任务 #98）：脚踩住不动，上半身整块按整像素起伏。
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
	float h = cell_px.y - 3.0 - px.y; // 离脚底多少像素
	float u = h / breath_body_px; // 脚底 0，头顶 1
	// 全身同一个节拍：先抬腰以上一格，吸满了胸口以上再抬一格（按最多 2 像素设计）。各处错开节拍的话，错位的边会像水波一样扫过身体
	float lift = floor(breath_px * (0.5 - 0.5 * cos(TIME * breath_rate + breath_offset)) + 0.5);
	float chest = floor(breath_body_px * 0.46);
	float waist = floor(breath_body_px * 0.32);
	lift = min(lift, step(chest, h) + step(waist, h));
	float sway = floor(breath_sway_px * breath_k * smoothstep(0.30, 1.0, u) * sin(TIME * breath_rate * 0.5 + breath_offset - u * 1.2) + 0.5);
	return clamp((px + vec2(sway, lift)) / cell_px, vec2(0.0005), vec2(0.9995));
}
