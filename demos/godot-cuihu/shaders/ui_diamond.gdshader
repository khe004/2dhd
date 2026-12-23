shader_type canvas_item;
// 把方形头像裁成菱形，空的地方垫深青灰
uniform vec4 back_color : source_color = vec4(0.157, 0.188, 0.184, 1.0);
// 头像是从大图里裁出来的一块时，这块在大图里的位置（x、y、宽、高，都按比例）
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = (UV - region.xy) / region.zw;
	float d = abs(p.x - 0.5) + abs(p.y - 0.5);
	COLOR = vec4(mix(back_color.rgb, c.rgb, c.a), step(d, 0.5));
}
