class_name QiAuraVFX
extends Node3D

# Five-layer 《逸剑风云决》-grade Dynamic 3D Qi Aura VFX System:
#   Layer A: Ground swirling fluid qi vortex + burst shockwave ring (qi_ground_vortex.gdshader)
#   Layer B: Back full-body flame curtain + Front low waist/ankle wisps (qi_aura_plume.gdshader)
#   Layer C: 3D triple-helix rising qi ribbons wrapping the 2D sprite (qi_helix_ribbon.gdshader)
#   Layer D: 1px pixel-aligned sprite contour rim glow (pixel_sprite_normal.gdshader) + dynamic OmniLight3D
#   Layer E: Rising pixel qi sparks + horizontal burst shock-motes (CPUParticles3D)
# ALL visual meshes & particles strictly use WaterSystem.LAYER_ABOVE_WATER (Layer 1) for real-time lake reflection!

enum QiStyle {
	CYAN_LOTUS = 0,     # 碧海青莲 — ice-cyan glacier vortex (homage to ref left)
	VIOLET_THUNDER = 1, # 紫霄玄功 — neon orchid-purple lightning aura (homage to ref right)
	SOLAR_YANG = 2,     # 纯阳金罡 — molten imperial gold flame (stunning on dusk pier)
}

const GUARD_STRENGTH := 0.72
const CHANNEL_STRENGTH := 1.00
const DEFAULT_FADE_OUT_SEC := 0.35
const BURST_DURATION := 0.46
const SWORD_BOOST_MULT := 1.18

const STYLES: Array[Dictionary] = [
	{
		"id": "cyan_lotus",
		"name": "碧海青莲",
		"hud_label": "V 碧海青莲",
		"core": Color(0.86, 1.00, 1.00),
		"mid": Color(0.02, 0.80, 1.00),
		"outer": Color(0.01, 0.28, 0.96),
		"rim": Color(0.08, 0.88, 1.00),
		"light": Color(0.05, 0.78, 1.00),
		"sword_core": Color(0.92, 1.00, 1.00),
		"sword_mid": Color(0.06, 0.88, 1.00),
		"sword_edge": Color(0.02, 0.36, 0.98),
	},
	{
		"id": "violet_thunder",
		"name": "紫霄玄功",
		"hud_label": "V 紫霄玄功",
		"core": Color(1.00, 0.86, 1.00),
		"mid": Color(0.76, 0.12, 1.00),
		"outer": Color(0.30, 0.02, 0.94),
		"rim": Color(0.86, 0.26, 1.00),
		"light": Color(0.72, 0.14, 1.00),
		"sword_core": Color(1.00, 0.88, 1.00),
		"sword_mid": Color(0.76, 0.14, 1.00),
		"sword_edge": Color(0.32, 0.02, 0.96),
	},
	{
		"id": "solar_yang",
		"name": "纯阳金罡",
		"hud_label": "V 纯阳金罡",
		"core": Color(1.00, 0.95, 0.72),
		"mid": Color(1.00, 0.52, 0.04),
		"outer": Color(0.92, 0.18, 0.01),
		"rim": Color(1.00, 0.72, 0.14),
		"light": Color(1.00, 0.56, 0.08),
		"sword_core": Color(1.00, 0.96, 0.78),
		"sword_mid": Color(1.00, 0.62, 0.08),
		"sword_edge": Color(0.94, 0.20, 0.02),
	},
]

# 五脉低饱和国风斗气预设（WORLDVIEW.md 4.1：主修心法脉系映射，保持 STYLES 3 经典循环零回归）
const VEIN_PRESETS: Dictionary = {
	"jingang": {
		"id": "vein_jingang",
		"vein_id": "jingang",
		"name": "金刚 · 暗铜金",
		"hud_label": "V 金刚暗铜",
		"fallback_style": QiStyle.SOLAR_YANG,
		"core": Color(0.95, 0.88, 0.70),
		"mid": Color(0.78, 0.56, 0.24),
		"outer": Color(0.46, 0.29, 0.10),
		"rim": Color(0.86, 0.64, 0.30),
		"light": Color(0.82, 0.58, 0.26),
		"sword_core": Color(0.96, 0.90, 0.74),
		"sword_mid": Color(0.80, 0.58, 0.26),
		"sword_edge": Color(0.50, 0.30, 0.11),
	},
	"jinglei": {
		"id": "vein_jinglei",
		"vein_id": "jinglei",
		"name": "惊雷 · 黛青紫",
		"hud_label": "V 惊雷黛紫",
		"fallback_style": QiStyle.VIOLET_THUNDER,
		"core": Color(0.88, 0.86, 0.96),
		"mid": Color(0.48, 0.40, 0.76),
		"outer": Color(0.22, 0.22, 0.50),
		"rim": Color(0.60, 0.50, 0.86),
		"light": Color(0.52, 0.44, 0.80),
		"sword_core": Color(0.92, 0.90, 0.98),
		"sword_mid": Color(0.52, 0.44, 0.80),
		"sword_edge": Color(0.26, 0.24, 0.54),
	},
	"xuanyin": {
		"id": "vein_xuanyin",
		"vein_id": "xuanyin",
		"name": "玄阴 · 冰青靛",
		"hud_label": "V 玄阴冰青",
		"fallback_style": QiStyle.CYAN_LOTUS,
		"core": Color(0.84, 0.94, 0.96),
		"mid": Color(0.26, 0.64, 0.76),
		"outer": Color(0.11, 0.32, 0.48),
		"rim": Color(0.36, 0.74, 0.84),
		"light": Color(0.28, 0.66, 0.78),
		"sword_core": Color(0.88, 0.96, 0.98),
		"sword_mid": Color(0.30, 0.68, 0.80),
		"sword_edge": Color(0.14, 0.36, 0.52),
	},
	"chunyang": {
		"id": "vein_chunyang",
		"vein_id": "chunyang",
		"name": "纯阳 · 暖赭金",
		"hud_label": "V 纯阳赭金",
		"fallback_style": QiStyle.SOLAR_YANG,
		"core": Color(0.98, 0.91, 0.74),
		"mid": Color(0.88, 0.54, 0.20),
		"outer": Color(0.62, 0.25, 0.08),
		"rim": Color(0.94, 0.64, 0.26),
		"light": Color(0.90, 0.56, 0.22),
		"sword_core": Color(0.99, 0.93, 0.78),
		"sword_mid": Color(0.90, 0.58, 0.22),
		"sword_edge": Color(0.66, 0.28, 0.10),
	},
	"houtu": {
		"id": "vein_houtu",
		"vein_id": "houtu",
		"name": "厚土 · 赭土黄",
		"hud_label": "V 厚土赭黄",
		"fallback_style": QiStyle.SOLAR_YANG,
		"core": Color(0.94, 0.88, 0.76),
		"mid": Color(0.66, 0.48, 0.26),
		"outer": Color(0.36, 0.24, 0.12),
		"rim": Color(0.76, 0.58, 0.34),
		"light": Color(0.70, 0.52, 0.30),
		"sword_core": Color(0.95, 0.90, 0.80),
		"sword_mid": Color(0.70, 0.52, 0.30),
		"sword_edge": Color(0.40, 0.27, 0.14),
	},
	"guiyuan": {
		"id": "vein_guiyuan",
		"vein_id": "guiyuan",
		"name": "混元 · 素白玉",
		"hud_label": "V 混元玉气",
		"fallback_style": QiStyle.CYAN_LOTUS,
		"core": Color(0.96, 0.97, 0.93),
		"mid": Color(0.70, 0.80, 0.74),
		"outer": Color(0.42, 0.54, 0.50),
		"rim": Color(0.82, 0.89, 0.84),
		"light": Color(0.76, 0.84, 0.79),
		"sword_core": Color(0.97, 0.98, 0.95),
		"sword_mid": Color(0.74, 0.83, 0.77),
		"sword_edge": Color(0.46, 0.58, 0.54),
	},
}

const SHADER_VORTEX_PATH := "res://shaders/qi_ground_vortex.gdshader"
const SHADER_PLUME_PATH := "res://shaders/qi_aura_plume.gdshader"
const SHADER_HELIX_PATH := "res://shaders/qi_helix_ribbon.gdshader"

# External link to player sprite ShaderMaterial (Layer D 1px contour rim glow)
var _sprite_mat: ShaderMaterial

# Five-layer scene nodes
var ground_glaze_mesh: MeshInstance3D
var ground_glaze_mat: ShaderMaterial
var ground_vortex_mesh: MeshInstance3D
var ground_vortex_mat: ShaderMaterial

var back_plume_mesh: MeshInstance3D
var back_plume_mat: ShaderMaterial
var front_wisp_mesh: MeshInstance3D
var front_wisp_mat: ShaderMaterial

var helix_root: Node3D
var helix_mesh: MeshInstance3D
var helix_mat: ShaderMaterial

var qi_light: OmniLight3D

var rising_sparks: CPUParticles3D
var rising_sparks_mat: StandardMaterial3D
var burst_motes: CPUParticles3D
var burst_motes_mat: StandardMaterial3D

# Runtime state
var style_index: int = QiStyle.CYAN_LOTUS
var active_vein_id: String = "" # 非空时采用五脉低饱和国风预设（VEIN_PRESETS），V 键手动切换时清空回经典 3 样式
var is_active: bool = false
var is_guard_mode: bool = false
var is_dusk: bool = false
var is_winter_snow: bool = false
var deterministic_frozen: bool = false

var aura_strength: float = 0.0
var power: float = 1.0 # 整体浓淡，入门心法调低
var rest_power: float = 1.0 # 运完功之后再打几折；有斗气球的内功是 0，气光让给球（qi_orb_fx.gd）
var _target_strength: float = 0.0
var _fade_rate: float = 5.5
var qi_phase: float = 0.0
var burst_progress: float = 1.0

# Smoothly interpolated palette colors (real-time V switching!)
var _cur_core: Color = STYLES[0]["core"]
var _cur_mid: Color = STYLES[0]["mid"]
var _cur_outer: Color = STYLES[0]["outer"]
var _cur_rim: Color = STYLES[0]["rim"]
var _cur_light: Color = STYLES[0]["light"]

var _spark_tex: ImageTexture
var _burst_tex: ImageTexture


func setup(sprite_mat: ShaderMaterial) -> void:
	_sprite_mat = sprite_mat
	if ground_vortex_mesh != null:
		return
	_build_textures()
	_build_layer_a_ground_vortex()
	_build_layer_b_plumes()
	_build_layer_c_helix_ribbons()
	_build_layer_d_light()
	_build_layer_e_particles()
	set_style(style_index, true)
	_apply_visuals()


func _build_textures() -> void:
	# Crisp 4x4 pixel diamond spark
	var img_s := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	var grid_s := [
		0.00, 0.55, 0.55, 0.00,
		0.55, 1.00, 1.00, 0.55,
		0.55, 1.00, 1.00, 0.55,
		0.00, 0.55, 0.55, 0.00,
	]
	for y in range(4):
		for x in range(4):
			img_s.set_pixel(x, y, Color(1.0, 1.0, 1.0, float(grid_s[y * 4 + x])))
	_spark_tex = ImageTexture.create_from_image(img_s)

	# Crisp 5x5 pixel star/shard for horizontal activation burst
	var img_b := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	var grid_b := [
		0.00, 0.00, 0.65, 0.00, 0.00,
		0.00, 0.70, 1.00, 0.70, 0.00,
		0.65, 1.00, 1.00, 1.00, 0.65,
		0.00, 0.70, 1.00, 0.70, 0.00,
		0.00, 0.00, 0.65, 0.00, 0.00,
	]
	for y in range(5):
		for x in range(5):
			img_b.set_pixel(x, y, Color(1.0, 1.0, 1.0, float(grid_b[y * 5 + x])))
	_burst_tex = ImageTexture.create_from_image(img_b)


func _build_layer_a_ground_vortex() -> void:
	# A0: Deep chromatic blend_mix glaze right beneath the additive vortex (y=+0.028m, render_priority=1)
	# Ensures vivid cobalt-cyan / royal-purple / molten-amber flame contrast even over bright white snow!
	var glaze_sh := Shader.new()
	glaze_sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float qi_phase = 0.0;
uniform float aura_strength = 1.0;
uniform vec3 outer_color : source_color = vec3(0.01, 0.28, 0.96);
uniform vec3 mid_color : source_color = vec3(0.02, 0.80, 1.00);
float h21(vec2 p){p=fract(p*vec2(127.1,311.7));p+=dot(p,p+34.53);return fract(p.x*p.y);}
float vn(vec2 p){vec2 i=floor(p);vec2 f=fract(p);vec2 u=f*f*(3.0-2.0*f);return mix(mix(h21(i),h21(i+vec2(1,0)),u.x),mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),u.x),u.y);}
void fragment(){
	if(aura_strength<=0.004) discard;
	vec2 p=(UV-0.5)*2.0; float r=length(p); if(r>0.97) discard;
	float a=atan(p.y,p.x);
	float sw=a+r*4.6-qi_phase*2.75;
	float n1=vn(vec2(cos(sw),sin(sw))*r*3.0+vec2(qi_phase*0.9,-qi_phase*0.7));
	float n2=vn(vec2(a*2.6,r*3.8-qi_phase*2.1)+n1*1.4);
	float arm=pow(0.5+0.5*sin(a*5.0+r*7.6-qi_phase*4.3+n1*3.1),1.8);
	float reach=0.52+arm*0.28+(n2-0.38)*0.26;
	float env=(1.0-smoothstep(reach*0.36,min(0.95,reach+0.15),r))*(1.0-smoothstep(0.84,0.97,r));
	float body=env*(0.42+0.68*arm)*smoothstep(0.18,0.68,n2+arm*0.45)+exp(-r*r*9.5)*0.62;
	float cov=clamp(body*aura_strength*0.78,0.0,0.82);
	if(cov<=0.015) discard;
	ALBEDO=mix(outer_color*0.52,mid_color*0.72,smoothstep(0.25,0.85,arm*0.65+exp(-r*r*6.0)*0.45));
	ALPHA=cov;
}
"""
	ground_glaze_mat = ShaderMaterial.new()
	ground_glaze_mat.shader = glaze_sh
	ground_glaze_mat.render_priority = 1

	var glaze_quad := QuadMesh.new()
	glaze_quad.size = Vector2(2.55, 2.55)
	ground_glaze_mesh = MeshInstance3D.new()
	ground_glaze_mesh.name = "QiGroundGlaze"
	ground_glaze_mesh.mesh = glaze_quad
	ground_glaze_mesh.material_override = ground_glaze_mat
	ground_glaze_mesh.position = Vector3(0.0, 0.028, 0.0)
	ground_glaze_mesh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	ground_glaze_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground_glaze_mesh.layers = WaterSystem.LAYER_ABOVE_WATER
	ground_glaze_mesh.visible = false
	add_child(ground_glaze_mesh)

	# A1: Primary blend_add fluid vortex + burst shockwave ring (y=+0.032m, render_priority=2)
	var sh := load(SHADER_VORTEX_PATH) as Shader
	ground_vortex_mat = ShaderMaterial.new()
	ground_vortex_mat.shader = sh
	ground_vortex_mat.render_priority = 2

	var quad := QuadMesh.new()
	quad.size = Vector2(2.55, 2.55)

	ground_vortex_mesh = MeshInstance3D.new()
	ground_vortex_mesh.name = "QiGroundVortex"
	ground_vortex_mesh.mesh = quad
	ground_vortex_mesh.material_override = ground_vortex_mat
	ground_vortex_mesh.position = Vector3(0.0, 0.032, 0.0)
	ground_vortex_mesh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	ground_vortex_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground_vortex_mesh.layers = WaterSystem.LAYER_ABOVE_WATER
	ground_vortex_mesh.visible = false
	add_child(ground_vortex_mesh)


func _build_layer_b_plumes() -> void:
	var sh := load(SHADER_PLUME_PATH) as Shader

	# B1: Back enveloping flame curtain (sits -0.14m behind SpriteMesh -> never obscures face!)
	back_plume_mat = ShaderMaterial.new()
	back_plume_mat.shader = sh
	back_plume_mat.render_priority = 1
	back_plume_mat.set_shader_parameter("billboard_depth_offset", -0.14)
	back_plume_mat.set_shader_parameter("is_front_wisp", 0.0)

	var quad_back := QuadMesh.new()
	quad_back.size = Vector2(2.36, 2.38)

	back_plume_mesh = MeshInstance3D.new()
	back_plume_mesh.name = "QiBackPlume"
	back_plume_mesh.mesh = quad_back
	back_plume_mesh.material_override = back_plume_mat
	back_plume_mesh.position = Vector3(0.0, 1.02, 0.0)
	back_plume_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	back_plume_mesh.layers = WaterSystem.LAYER_ABOVE_WATER
	back_plume_mesh.visible = false
	add_child(back_plume_mesh)

	# B2: Front low airy wisps curling gently around boots & sides (strictly below chest/face!)
	front_wisp_mat = ShaderMaterial.new()
	front_wisp_mat.shader = sh
	front_wisp_mat.render_priority = 3
	front_wisp_mat.set_shader_parameter("billboard_depth_offset", 0.11)
	front_wisp_mat.set_shader_parameter("is_front_wisp", 1.0)

	var quad_front := QuadMesh.new()
	quad_front.size = Vector2(1.52, 0.78)

	front_wisp_mesh = MeshInstance3D.new()
	front_wisp_mesh.name = "QiFrontWisp"
	front_wisp_mesh.mesh = quad_front
	front_wisp_mesh.material_override = front_wisp_mat
	front_wisp_mesh.position = Vector3(0.0, 0.34, 0.0)
	front_wisp_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	front_wisp_mesh.layers = WaterSystem.LAYER_ABOVE_WATER
	front_wisp_mesh.visible = false
	add_child(front_wisp_mesh)


func _build_layer_c_helix_ribbons() -> void:
	var sh := load(SHADER_HELIX_PATH) as Shader
	helix_mat = ShaderMaterial.new()
	helix_mat.shader = sh
	helix_mat.render_priority = 4

	helix_root = Node3D.new()
	helix_root.name = "QiHelixRoot"
	add_child(helix_root)

	helix_mesh = MeshInstance3D.new()
	helix_mesh.name = "QiHelixRibbons"
	helix_mesh.mesh = _generate_triple_helix_mesh()
	helix_mesh.material_override = helix_mat
	helix_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	helix_mesh.layers = WaterSystem.LAYER_ABOVE_WATER
	helix_mesh.visible = false
	helix_root.add_child(helix_mesh)


func _generate_triple_helix_mesh() -> ArrayMesh:
	# Build 3 intertwining 3D ascending spiral qi ribbons around the swordsman
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ribbon_count := 3
	var segs := 44
	for r_idx in range(ribbon_count):
		var phase_off := float(r_idx) * (TAU / float(ribbon_count))
		var y_min := 0.06 + float(r_idx) * 0.03
		var y_max := 1.46 + float(r_idx) * 0.06
		var turns := 1.28 + float(r_idx % 2) * 0.16

		for i in range(segs):
			var u0 := float(i) / float(segs)
			var u1 := float(i + 1) / float(segs)

			var a0 := phase_off + u0 * TAU * turns
			var a1 := phase_off + u1 * TAU * turns

			# Wide swirl around feet, hugging body at waist, graceful outward flare near crown
			var rad0 := lerpf(0.66, 0.44, sin(u0 * PI * 0.85)) + 0.09 * pow(u0, 2.2)
			var rad1 := lerpf(0.66, 0.44, sin(u1 * PI * 0.85)) + 0.09 * pow(u1, 2.2)

			var y0 := lerpf(y_min, y_max, pow(u0, 0.92))
			var y1 := lerpf(y_min, y_max, pow(u1, 0.92))

			# Ribbon width: generous swirling energy band around legs/waist, graceful thin taper above shoulders
			var w0 := (0.055 + 0.082 * sin(u0 * PI)) * lerpf(1.15, 0.60, smoothstep(0.55, 0.95, u0))
			var w1 := (0.055 + 0.082 * sin(u1 * PI)) * lerpf(1.15, 0.60, smoothstep(0.55, 0.95, u1))

			var c0 := Vector3(cos(a0) * rad0, y0, sin(a0) * rad0)
			var c1 := Vector3(cos(a1) * rad1, y1, sin(a1) * rad1)

			# Tilted half-vertical, half-radial binormal makes ribbons visible from BOTH oblique cam & lake mirror!
			var dir_rad0 := Vector3(cos(a0), 0.0, sin(a0))
			var dir_rad1 := Vector3(cos(a1), 0.0, sin(a1))
			var half0 := (Vector3(0.0, 0.82, 0.0) + dir_rad0 * 0.57).normalized() * (w0 * 0.5)
			var half1 := (Vector3(0.0, 0.82, 0.0) + dir_rad1 * 0.57).normalized() * (w1 * 0.5)

			var p00 := c0 - half0
			var p01 := c0 + half0
			var p10 := c1 - half1
			var p11 := c1 + half1

			st.set_normal(dir_rad0)
			st.set_uv(Vector2(u0, 0.0))
			st.add_vertex(p00)

			st.set_normal(dir_rad0)
			st.set_uv(Vector2(u0, 1.0))
			st.add_vertex(p01)

			st.set_normal(dir_rad1)
			st.set_uv(Vector2(u1, 1.0))
			st.add_vertex(p11)

			st.set_normal(dir_rad0)
			st.set_uv(Vector2(u0, 0.0))
			st.add_vertex(p00)

			st.set_normal(dir_rad1)
			st.set_uv(Vector2(u1, 1.0))
			st.add_vertex(p11)

			st.set_normal(dir_rad1)
			st.set_uv(Vector2(u1, 0.0))
			st.add_vertex(p10)

	return st.commit()


func _build_layer_d_light() -> void:
	# Positioned low & gently forward so it paints vivid chromatic qi glow onto snow/stone/pier
	# and upward onto robe normal folds WITHOUT blowing out the swordsman's face or white robe!
	qi_light = OmniLight3D.new()
	qi_light.name = "QiBodyLight"
	qi_light.position = Vector3(0.0, 0.34, 0.44)
	qi_light.omni_range = 4.4
	qi_light.omni_attenuation = 1.62
	qi_light.light_energy = 0.0
	qi_light.shadow_enabled = false
	qi_light.visible = false
	add_child(qi_light)


func _build_layer_e_particles() -> void:
	# E1: Continuous ascending pixel qi sparks (Layer 1 for lake reflection!)
	rising_sparks = CPUParticles3D.new()
	rising_sparks.name = "QiRisingSparks"
	rising_sparks.amount = 56
	rising_sparks.lifetime = 1.18
	rising_sparks.preprocess = 0.0
	rising_sparks.one_shot = false
	rising_sparks.local_coords = false
	rising_sparks.emitting = false
	rising_sparks.position = Vector3(0.0, 0.14, 0.0)
	rising_sparks.layers = WaterSystem.LAYER_ABOVE_WATER
	rising_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sq := QuadMesh.new()
	sq.size = Vector2(0.078, 0.078)
	rising_sparks_mat = StandardMaterial3D.new()
	rising_sparks_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rising_sparks_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	rising_sparks_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	rising_sparks_mat.albedo_texture = _spark_tex
	rising_sparks_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rising_sparks_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rising_sparks_mat.vertex_color_use_as_albedo = true
	rising_sparks_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sq.material = rising_sparks_mat
	rising_sparks.mesh = sq

	rising_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	rising_sparks.emission_ring_axis = Vector3.UP
	rising_sparks.emission_ring_radius = 0.62
	rising_sparks.emission_ring_inner_radius = 0.16
	rising_sparks.emission_ring_height = 0.16
	rising_sparks.direction = Vector3(0.0, 1.0, 0.0)
	rising_sparks.spread = 18.0
	rising_sparks.initial_velocity_min = 1.05
	rising_sparks.initial_velocity_max = 2.15
	rising_sparks.gravity = Vector3(0.0, 0.25, 0.0)
	rising_sparks.radial_accel_min = -0.35
	rising_sparks.radial_accel_max = 0.45
	rising_sparks.scale_amount_min = 0.55
	rising_sparks.scale_amount_max = 1.35
	add_child(rising_sparks)

	# E2: Activation horizontal expanding qi shard burst (Layer 1!)
	burst_motes = CPUParticles3D.new()
	burst_motes.name = "QiBurstMotes"
	burst_motes.amount = 36
	burst_motes.lifetime = 0.50
	burst_motes.one_shot = true
	burst_motes.explosiveness = 0.94
	burst_motes.local_coords = false
	burst_motes.emitting = false
	burst_motes.position = Vector3(0.0, 0.14, 0.0)
	burst_motes.layers = WaterSystem.LAYER_ABOVE_WATER
	burst_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var bq := QuadMesh.new()
	bq.size = Vector2(0.088, 0.088)
	burst_motes_mat = StandardMaterial3D.new()
	burst_motes_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	burst_motes_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	burst_motes_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	burst_motes_mat.albedo_texture = _burst_tex
	burst_motes_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	burst_motes_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	burst_motes_mat.vertex_color_use_as_albedo = true
	burst_motes_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	bq.material = burst_motes_mat
	burst_motes.mesh = bq

	burst_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	burst_motes.emission_ring_axis = Vector3.UP
	burst_motes.emission_ring_radius = 0.28
	burst_motes.emission_ring_inner_radius = 0.10
	burst_motes.emission_ring_height = 0.06
	burst_motes.direction = Vector3(0.0, 0.18, 0.0)
	burst_motes.spread = 88.0
	burst_motes.initial_velocity_min = 0.65
	burst_motes.initial_velocity_max = 1.45
	burst_motes.radial_accel_min = 4.2
	burst_motes.radial_accel_max = 7.4
	burst_motes.gravity = Vector3(0.0, -0.45, 0.0)
	burst_motes.scale_amount_min = 0.70
	burst_motes.scale_amount_max = 1.45
	add_child(burst_motes)

	_refresh_particle_ramps()


func _refresh_particle_ramps() -> void:
	if rising_sparks != null:
		var g := Gradient.new()
		g.set_color(0, Color(_cur_core.r, _cur_core.g, _cur_core.b, 0.96))
		g.add_point(0.38, Color(_cur_mid.r, _cur_mid.g, _cur_mid.b, 0.90))
		g.add_point(0.78, Color(_cur_outer.r, _cur_outer.g, _cur_outer.b, 0.45))
		g.set_color(1, Color(_cur_outer.r, _cur_outer.g, _cur_outer.b, 0.0))
		rising_sparks.color_ramp = g
	if burst_motes != null:
		var gb := Gradient.new()
		gb.set_color(0, Color(_cur_core.r, _cur_core.g, _cur_core.b, 1.0))
		gb.add_point(0.42, Color(_cur_mid.r, _cur_mid.g, _cur_mid.b, 0.92))
		gb.set_color(1, Color(_cur_outer.r, _cur_outer.g, _cur_outer.b, 0.0))
		burst_motes.color_ramp = gb


func activate(p_style: int = -1, trigger_burst: bool = true) -> void:
	deterministic_frozen = false
	if p_style >= 0 and active_vein_id == "":
		set_style(p_style, not is_active)
	elif active_vein_id != "" and not is_active:
		var st := _get_active_palette()
		_cur_core = st["core"]
		_cur_mid = st["mid"]
		_cur_outer = st["outer"]
		_cur_rim = st["rim"]
		_cur_light = st["light"]
		_refresh_particle_ramps()
	is_active = true
	is_guard_mode = false
	_target_strength = CHANNEL_STRENGTH * power
	_fade_rate = 6.2
	if trigger_burst:
		burst_progress = 0.0
		if burst_motes != null:
			burst_motes.restart()
			burst_motes.emitting = true
	if rising_sparks != null:
		rising_sparks.emitting = true
	_apply_visuals()


func set_guard_mode(guard: bool) -> void:
	if not is_active:
		return
	is_guard_mode = guard
	_target_strength = (GUARD_STRENGTH * rest_power if guard else CHANNEL_STRENGTH) * power
	_fade_rate = 4.6


func deactivate(fade_duration: float = DEFAULT_FADE_OUT_SEC, immediate: bool = false) -> void:
	deterministic_frozen = false
	is_active = false
	is_guard_mode = false
	_target_strength = 0.0
	if immediate or fade_duration <= 0.001:
		aura_strength = 0.0
		burst_progress = 1.0
		if rising_sparks != null:
			rising_sparks.emitting = false
		if burst_motes != null:
			burst_motes.emitting = false
		_apply_visuals()
	else:
		_fade_rate = maxf(aura_strength, 0.4) / fade_duration
		if rising_sparks != null:
			rising_sparks.emitting = false


func _get_active_palette() -> Dictionary:
	if active_vein_id != "" and VEIN_PRESETS.has(active_vein_id):
		return VEIN_PRESETS[active_vein_id] as Dictionary
	return STYLES[posmod(style_index, STYLES.size())]


func apply_vein_preset(vein_id: String, immediate: bool = false) -> bool:
	if not VEIN_PRESETS.has(vein_id):
		return false
	active_vein_id = vein_id
	var st := _get_active_palette()
	style_index = int(st.get("fallback_style", QiStyle.CYAN_LOTUS))
	if immediate:
		_cur_core = st["core"]
		_cur_mid = st["mid"]
		_cur_outer = st["outer"]
		_cur_rim = st["rim"]
		_cur_light = st["light"]
		_refresh_particle_ramps()
		_apply_visuals()
	return true


func clear_vein_preset() -> void:
	active_vein_id = ""


func set_style(idx: int, immediate: bool = false) -> void:
	active_vein_id = ""
	style_index = posmod(idx, STYLES.size())
	var st := _get_active_palette()
	if immediate:
		_cur_core = st["core"]
		_cur_mid = st["mid"]
		_cur_outer = st["outer"]
		_cur_rim = st["rim"]
		_cur_light = st["light"]
		_refresh_particle_ramps()
		_apply_visuals()


func cycle_style() -> int:
	set_style((style_index + 1) % STYLES.size(), false)
	return style_index


func set_dusk_mode(dusk: bool) -> void:
	is_dusk = dusk


func set_winter_mode(winter: bool) -> void:
	is_winter_snow = winter


func set_deterministic_pose(
	p_style: int,
	p_guard_mode: bool,
	p_phase: float = 1.35,
	p_burst_prog: float = 0.24
) -> void:
	deterministic_frozen = true
	is_active = true
	is_guard_mode = p_guard_mode
	active_vein_id = ""
	style_index = posmod(p_style, STYLES.size())
	var st := _get_active_palette()
	_cur_core = st["core"]
	_cur_mid = st["mid"]
	_cur_outer = st["outer"]
	_cur_rim = st["rim"]
	_cur_light = st["light"]
	aura_strength = GUARD_STRENGTH if p_guard_mode else CHANNEL_STRENGTH
	_target_strength = aura_strength
	qi_phase = p_phase
	burst_progress = clampf(p_burst_prog, 0.0, 1.0)
	if helix_root != null:
		helix_root.rotation.y = p_phase * 2.15
	_refresh_particle_ramps()
	if rising_sparks != null:
		rising_sparks.restart()
		rising_sparks.emitting = true
	if burst_motes != null and burst_progress < 0.85:
		burst_motes.restart()
		burst_motes.emitting = true
	_apply_visuals()


func set_deterministic_vein_pose(
	vein_id: String,
	p_guard_mode: bool,
	p_phase: float = 1.45,
	p_burst_prog: float = 0.36
) -> bool:
	if not VEIN_PRESETS.has(vein_id):
		return false
	deterministic_frozen = true
	is_active = true
	is_guard_mode = p_guard_mode
	active_vein_id = vein_id
	var st := _get_active_palette()
	style_index = int(st.get("fallback_style", QiStyle.CYAN_LOTUS))
	_cur_core = st["core"]
	_cur_mid = st["mid"]
	_cur_outer = st["outer"]
	_cur_rim = st["rim"]
	_cur_light = st["light"]
	aura_strength = GUARD_STRENGTH if p_guard_mode else CHANNEL_STRENGTH
	_target_strength = aura_strength
	qi_phase = p_phase
	burst_progress = clampf(p_burst_prog, 0.0, 1.0)
	if helix_root != null:
		helix_root.rotation.y = p_phase * 2.15
	_refresh_particle_ramps()
	if rising_sparks != null:
		rising_sparks.restart()
		rising_sparks.emitting = true
	if burst_motes != null and burst_progress < 0.85:
		burst_motes.restart()
		burst_motes.emitting = true
	_apply_visuals()
	return true


func get_style_name() -> String:
	return str(_get_active_palette()["name"])


func get_style_hud_label() -> String:
	return str(_get_active_palette()["hud_label"])


func get_style_accent_color() -> Color:
	return _get_active_palette()["rim"]


func get_sword_qi_override() -> Dictionary:
	if not is_active and aura_strength < 0.15:
		return {}
	var st := _get_active_palette()
	return {
		"style_id": st["id"],
		"style_name": st["name"],
		"core_color": st["sword_core"],
		"mid_color": st["sword_mid"],
		"edge_color": st["sword_edge"],
		"light_color": st["light"],
		"spark_color": st["mid"],
		"intensity_mult": SWORD_BOOST_MULT,
	}


func get_all_visual_nodes() -> Array[VisualInstance3D]:
	var arr: Array[VisualInstance3D] = []
	for n in [ground_glaze_mesh, ground_vortex_mesh, back_plume_mesh, front_wisp_mesh, helix_mesh, rising_sparks, burst_motes]:
		if n is VisualInstance3D:
			arr.append(n as VisualInstance3D)
	return arr


func _process(delta: float) -> void:
	if deterministic_frozen:
		# Still keep shader colors/uniforms synced in case lighting changes
		_apply_visuals()
		return

	if is_active or aura_strength > 0.002 or burst_progress < 0.999:
		qi_phase += delta * (1.28 if not is_guard_mode else 1.05)

		if absf(aura_strength - _target_strength) > 0.0005:
			aura_strength = move_toward(aura_strength, _target_strength, delta * _fade_rate)
		else:
			aura_strength = _target_strength

		if burst_progress < 1.0:
			burst_progress = minf(1.0, burst_progress + delta / BURST_DURATION)

		# Smooth real-time style color interpolation on V switch or primary vein switch
		var st := _get_active_palette()
		var ct := clampf(delta * 7.5, 0.0, 1.0)
		var prev_mid := _cur_mid
		_cur_core = _cur_core.lerp(st["core"], ct)
		_cur_mid = _cur_mid.lerp(st["mid"], ct)
		_cur_outer = _cur_outer.lerp(st["outer"], ct)
		_cur_rim = _cur_rim.lerp(st["rim"], ct)
		_cur_light = _cur_light.lerp(st["light"], ct)
		if absf(prev_mid.r - _cur_mid.r) + absf(prev_mid.g - _cur_mid.g) + absf(prev_mid.b - _cur_mid.b) > 0.02:
			_refresh_particle_ramps()

		if helix_root != null:
			helix_root.rotation.y += delta * (2.45 if not is_guard_mode else 1.85)

		_apply_visuals()
	else:
		# Keep color synced when inactive so next activation starts with selected style immediately
		var st := _get_active_palette()
		_cur_core = st["core"]
		_cur_mid = st["mid"]
		_cur_outer = st["outer"]
		_cur_rim = st["rim"]
		_cur_light = st["light"]


func _apply_visuals() -> void:
	var vis := aura_strength > 0.005 or burst_progress < 0.995
	var dusk_gain := 1.08 if is_dusk else (0.94 if is_winter_snow else 1.00)
	var guard_scale := lerpf(0.84, 1.00, clampf((aura_strength - 0.50) / 0.50, 0.0, 1.0))

	# Layer A: Ground Chromatic Glaze + Swirling Additive Vortex
	if ground_glaze_mesh != null and ground_glaze_mat != null:
		ground_glaze_mesh.visible = aura_strength > 0.005
		ground_glaze_mesh.scale = Vector3(guard_scale, guard_scale, 1.0)
		ground_glaze_mat.set_shader_parameter("qi_phase", qi_phase)
		ground_glaze_mat.set_shader_parameter("aura_strength", aura_strength)
		ground_glaze_mat.set_shader_parameter("outer_color", _cur_outer)
		ground_glaze_mat.set_shader_parameter("mid_color", _cur_mid)

	if ground_vortex_mesh != null and ground_vortex_mat != null:
		ground_vortex_mesh.visible = vis
		ground_vortex_mesh.scale = Vector3(guard_scale, guard_scale, 1.0)
		ground_vortex_mat.set_shader_parameter("qi_phase", qi_phase)
		ground_vortex_mat.set_shader_parameter("aura_strength", aura_strength)
		ground_vortex_mat.set_shader_parameter("burst_progress", burst_progress)
		ground_vortex_mat.set_shader_parameter("intensity", 0.88 * dusk_gain)
		ground_vortex_mat.set_shader_parameter("core_color", _cur_core)
		ground_vortex_mat.set_shader_parameter("mid_color", _cur_mid)
		ground_vortex_mat.set_shader_parameter("outer_color", _cur_outer)

	# Layer B: Back Main Plume (bold roaring silhouette flames!) + Front Low Wisp (delicate ankle flank trails)
	if back_plume_mesh != null and back_plume_mat != null:
		back_plume_mesh.visible = aura_strength > 0.005
		back_plume_mesh.scale = Vector3(guard_scale, lerpf(0.86, 1.0, aura_strength), 1.0)
		back_plume_mat.set_shader_parameter("qi_phase", qi_phase)
		back_plume_mat.set_shader_parameter("aura_strength", aura_strength)
		back_plume_mat.set_shader_parameter("intensity", 1.58 * dusk_gain)
		back_plume_mat.set_shader_parameter("core_color", _cur_core)
		back_plume_mat.set_shader_parameter("mid_color", _cur_mid)
		back_plume_mat.set_shader_parameter("outer_color", _cur_outer)

	if front_wisp_mesh != null and front_wisp_mat != null:
		front_wisp_mesh.visible = aura_strength > 0.005
		front_wisp_mesh.scale = Vector3(guard_scale, guard_scale, 1.0)
		front_wisp_mat.set_shader_parameter("qi_phase", qi_phase * 1.12)
		front_wisp_mat.set_shader_parameter("aura_strength", aura_strength * 0.85)
		front_wisp_mat.set_shader_parameter("intensity", 0.52 * dusk_gain)
		front_wisp_mat.set_shader_parameter("core_color", _cur_core)
		front_wisp_mat.set_shader_parameter("mid_color", _cur_mid)
		front_wisp_mat.set_shader_parameter("outer_color", _cur_outer)

	# Layer C: 3D Triple Helix Ribbons
	if helix_mesh != null and helix_mat != null:
		helix_mesh.visible = aura_strength > 0.005
		helix_root.scale = Vector3(guard_scale, lerpf(0.88, 1.0, aura_strength), guard_scale)
		helix_mat.set_shader_parameter("qi_phase", qi_phase)
		helix_mat.set_shader_parameter("aura_strength", aura_strength)
		helix_mat.set_shader_parameter("intensity", 1.24 * dusk_gain)
		helix_mat.set_shader_parameter("core_color", _cur_core)
		helix_mat.set_shader_parameter("mid_color", _cur_mid)
		helix_mat.set_shader_parameter("outer_color", _cur_outer)

	# Layer D: 1px Sprite Contour Rim Glow + Close-up Dynamic OmniLight3D (never blows out face!)
	if _sprite_mat != null:
		var rim_str := aura_strength * (1.02 if is_dusk else 0.90)
		_sprite_mat.set_shader_parameter("qi_glow_strength", rim_str)
		_sprite_mat.set_shader_parameter("qi_glow_color", _cur_rim)
		_sprite_mat.set_shader_parameter("qi_pulse_phase", qi_phase)

	if qi_light != null:
		var pulse := 0.90 + 0.10 * sin(qi_phase * 7.2)
		var burst_flash := (1.0 - smoothstep(0.0, 0.45, burst_progress)) * 0.24
		var base_e := (0.76 if is_dusk else 0.58) * aura_strength * pulse + burst_flash
		qi_light.visible = base_e > 0.01
		qi_light.light_color = _cur_light
		qi_light.light_energy = base_e

	# Layer E: Rising pixel sparks emission scale
	if rising_sparks_mat != null:
		rising_sparks_mat.albedo_color = Color(1.0, 1.0, 1.0, clampf(aura_strength * 1.15, 0.0, 1.0))
	if rising_sparks != null:
		var want_sparks := is_active and aura_strength > 0.15
		if not deterministic_frozen and rising_sparks.emitting != want_sparks:
			rising_sparks.emitting = want_sparks
