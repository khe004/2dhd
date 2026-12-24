shader_type canvas_item;
// 对话框里的半身立绘：胸口以下用枯笔收边，化进后面的墨团。数值都按 768×1024 的立绘像素写，每人一份在 data/ui_busts.json。
uniform sampler2D edge_noise : filter_linear;
uniform float cut_y = 620.0; // 正中间收到哪里
uniform float center_x = 384.0;
uniform float half_width = 330.0; // 两侧留多宽
uniform vec2 trim_right = vec2(9999.0, 9999.0); // 右下角多出来的东西（拂尘、兵器）从 x 右边、y 以下收掉
uniform vec2 art_size = vec2(768.0, 1024.0);

void fragment() {
	vec2 p = UV * art_size;
	vec3 n = texture(edge_noise, UV).rgb - 0.5;
	float q = abs(p.x - center_x) / half_width;
	float lim = cut_y - 150.0 * q * q * q + 168.0 * n.r + 34.0 * n.g;
	float a = 1.0 - smoothstep(-26.0, 38.0, p.y - lim);
	a *= 1.0 - smoothstep(1.02, 1.32, q + 0.5 * n.b);
	a *= 1.0 - smoothstep(-14.0, 10.0, p.x - trim_right.x) * smoothstep(-20.0, 15.0, p.y - trim_right.y);
	COLOR.a *= a;
}
