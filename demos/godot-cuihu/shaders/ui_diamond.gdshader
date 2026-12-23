shader_type canvas_item;
// 把方形头像裁成菱形，空的地方垫深青灰
uniform vec4 back_color : source_color = vec4(0.157, 0.188, 0.184, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float d = abs(UV.x - 0.5) + abs(UV.y - 0.5);
	COLOR = vec4(mix(back_color.rgb, c.rgb, c.a), step(d, 0.5));
}
