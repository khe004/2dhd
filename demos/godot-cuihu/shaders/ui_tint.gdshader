shader_type canvas_item;
// 只取贴图的明暗和透明，换成指定颜色。武学页环里的淡彩用。
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float l = clamp(dot(t.rgb, vec3(0.3, 0.59, 0.11)) * 1.7, 0.0, 1.0);
	COLOR = vec4(tint.rgb * mix(0.25, 0.75, l), t.a);
}
