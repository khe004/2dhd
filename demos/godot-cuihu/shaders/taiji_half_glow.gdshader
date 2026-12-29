shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
// 半边太极外面一圈柔光，不写深度
#include "res://shaders/taiji_half_shape.gdshaderinc"

uniform float quad_size = 7.0;
uniform float radius = 2.3;
uniform float spin = 0.0;
uniform float strength = 1.0;
uniform vec3 glow_color : source_color = vec3(0.42, 0.52, 1.0);

void fragment() {
	float px = quad_size / 0.07;
	vec2 p = ((floor(UV * px) + 0.5) / px - 0.5) * vec2(1.0, -1.0) * quad_size / radius;
	float d = max(fish_sd(turn(p, spin)), 0.0);
	float edge = 1.0 - smoothstep(0.7, 1.0, length(p) * radius / (quad_size * 0.5));
	ALBEDO = glow_color * exp(-d * 5.0) * 0.55 * strength * edge;
}
