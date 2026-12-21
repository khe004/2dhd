class_name RegionLuoyangInterior
extends Node3D

## 洛阳第一批内景区域（Phase 3A 看板 #19）：
## 统一承载三座洛阳独立内景，经由 WorldRouter 0.40s 墨幕无缝切换进出：
##   1. C01_ly_wuguan_yard   — 中州武馆·演武院（半室外青石院落、演武台、兵器架、月亮门、木桩试手切入战棋、周铁拳）
##   2. C01_ly_inn_hall      — 洛水客栈·大堂（暖灯酒肆、柜台与酒坛墙、4 组木桌凳、二楼封梯提示、客栈掌柜住店歇息）
##   3. C01_ly_shuyuan_hall  — 洛邑书院·讲堂（高台讲席、墨竹山水屏风、笔架、6 座古籍书架、4 组书案、书院学正诵经/抄书）
##
## 离开任意内景时由 WorldRouter 整棵释放并清除 AtmosphereSystem 室内光照覆盖与材质表，零节点/材质泄漏。

signal wuguan_spar_requested()
signal toast_requested(msg: String)

const ID_WUGUAN := "C01_ly_wuguan_yard"
const ID_INN := "C01_ly_inn_hall"
const ID_SHUYUAN := "C01_ly_shuyuan_hall"

const WUGUAN_DUMMY_POS := Vector3(1.75, 0.08, 0.35)
const INN_STAIRS_POINT_POS := Vector3(4.05, 0.0, 0.55)

var region_id: String = ""
var player: PlayerController = null
var collision_body: StaticBody3D = null
var interior_lights: Array[OmniLight3D] = []
var region_world_mats: Array[ShaderMaterial] = []
var region_veg_mats: Array[ShaderMaterial] = []
var interactive_points: Array[Dictionary] = []
var dummy_node: Node3D = null
var exit_beacon_node: Node3D = null
var silhouette: OcclusionSilhouette = null


# ====================================================================== 各内景精准可走高度函数
static func sample_walkable_height_wuguan(p: Vector2, _is_upper: bool = false) -> float:
	# 院落青石区（X in [-5.40, 5.40], Z in [-4.05, 4.30]）
	if p.x < -5.40 or p.x > 5.40 or p.y < -4.05 or p.y > 4.30:
		return -999.0
	# 北侧演武石台台阶（X in [-1.55, 1.55], Z in [-2.00, -1.40]）：平滑 0.0 -> 0.24
	if p.x >= -1.55 and p.x <= 1.55 and p.y >= -2.00 and p.y <= -1.40:
		var t := clampf((-1.40 - p.y) / 0.60, 0.0, 1.0)
		return lerpf(0.0, 0.24, t)
	# 演武石台台面（X in [-4.45, 4.45], Z in [-4.05, -2.00]）
	if p.x >= -4.45 and p.x <= 4.45 and p.y <= -2.00:
		return 0.24
	return 0.0


static func sample_walkable_height_inn(p: Vector2, _is_upper: bool = false) -> float:
	if p.x >= -4.98 and p.x <= 4.98 and p.y >= -3.55 and p.y <= 3.68:
		return 0.0
	return -999.0


static func sample_walkable_height_shuyuan(p: Vector2, _is_upper: bool = false) -> float:
	if p.x < -4.98 or p.x > 4.98 or p.y < -3.55 or p.y > 3.68:
		return -999.0
	# 讲席石阶（X in [-1.40, 1.40], Z in [-1.55, -1.20]）：平滑 0.0 -> 0.22
	if p.x >= -1.40 and p.x <= 1.40 and p.y >= -1.55 and p.y <= -1.20:
		var t := clampf((-1.20 - p.y) / 0.35, 0.0, 1.0)
		return lerpf(0.0, 0.22, t)
	# 讲席高台（X in [-2.85, 2.85], Z in [-3.55, -1.55]）
	if p.x >= -2.85 and p.x <= 2.85 and p.y <= -1.55:
		return 0.22
	return 0.0


static func walkable_callable_for(p_region_id: String) -> Callable:
	match p_region_id:
		ID_WUGUAN:
			return Callable(RegionLuoyangInterior, "sample_walkable_height_wuguan")
		ID_INN:
			return Callable(RegionLuoyangInterior, "sample_walkable_height_inn")
		ID_SHUYUAN:
			return Callable(RegionLuoyangInterior, "sample_walkable_height_shuyuan")
	return Callable()


# ====================================================================== 场景构建总入口
func build(p_region_id: String, p_player: PlayerController) -> Dictionary:
	region_id = p_region_id
	player = p_player
	name = "Region_" + region_id

	collision_body = StaticBody3D.new()
	collision_body.name = "InteriorCollisions"
	collision_body.collision_layer = CollisionBuilder.LAYER_LOWER
	collision_body.collision_mask = 0
	add_child(collision_body)

	var shelter_min := Vector3(-12.0, -2.0, -12.0)
	var shelter_max := Vector3(12.0, 10.0, 12.0)
	var env_override: Dictionary = {}

	match region_id:
		ID_WUGUAN:
			_build_wuguan_yard()
			shelter_min = Vector3(-4.6, 0.0, -4.8)
			shelter_max = Vector3(4.6, 5.2, -2.4)
			env_override = {
				"enclosed": false,
				"hide_god_rays": true,
				"sun_energy_scale": 0.96,
				"ambient_energy_scale": 1.08,
				"fog_density": 0.004,
			}
		ID_INN:
			_build_inn_hall()
			env_override = {
				"enclosed": true,
				"hide_god_rays": true,
				"sun_energy": 0.68,
				"sun_color": Color(0.95, 0.93, 0.88),
				"ambient_color": Color(0.56, 0.60, 0.62),
				"ambient_energy": 0.60,
				"fog_density": 0.002,
				"fog_color": Color(0.14, 0.16, 0.18),
				"sky_top_color": Color(0.05, 0.06, 0.08),
				"sky_horizon_color": Color(0.09, 0.11, 0.13),
				"ground_horizon_color": Color(0.05, 0.06, 0.07),
				"glow_intensity": 0.42,
			}
		ID_SHUYUAN:
			_build_shuyuan_hall()
			env_override = {
				"enclosed": true,
				"hide_god_rays": true,
				"sun_energy_scale": 0.62,
				"sun_color": Color(1.00, 0.93, 0.80),
				"ambient_color": Color(0.64, 0.64, 0.58),
				"ambient_energy": 0.62,
				"fog_density": 0.002,
				"fog_color": Color(0.14, 0.16, 0.15),
				"sky_top_color": Color(0.05, 0.07, 0.08),
				"sky_horizon_color": Color(0.10, 0.13, 0.14),
				"ground_horizon_color": Color(0.05, 0.06, 0.06),
				"glow_intensity": 0.50,
			}

	_collect_materials()
	# 侠客被家具/高台/书架遮挡时显示青灰半透明剪影（离开内景自动随本节点释放）
	if player != null:
		silhouette = OcclusionSilhouette.attach(player.sprite_mesh, player.sprite_mat, Color(0.56, 0.72, 0.70, 0.40), self)

	return {
		"world_materials": region_world_mats,
		"veg_materials": region_veg_mats,
		"collision_body": collision_body,
		"shelter_min": shelter_min,
		"shelter_max": shelter_max,
		"env_override": env_override,
	}


# ====================================================================== 1. 中州武馆 · 演武院
func _build_wuguan_yard() -> void:
	var arch := Node3D.new()
	arch.name = "WuguanArchitecture"
	add_child(arch)
	GlbLoader.instantiate_glb("ly_int_wuguan_yard.glb", arch, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "WuguanYardShell")

	var props := Node3D.new()
	props.name = "WuguanProps"
	add_child(props)
	# 两座兵器架（西墙旁 & 东墙演武台侧）
	GlbLoader.instantiate_glb("ly_int_weapon_rack.glb", props, Vector3(-4.55, 0.0, -0.55), Vector3(0.0, 90.0, 0.0), Vector3.ONE, "WeaponRackWest")
	GlbLoader.instantiate_glb("ly_int_weapon_rack.glb", props, Vector3(4.55, 0.0, -2.55), Vector3(0.0, -90.0, 0.0), Vector3.ONE, "WeaponRackEast")
	# 复用既有木桶/木箱/秋竹（竹丛立于东月亮门外透景，不进可走区）
	GlbLoader.instantiate_glb("prop_barrel.glb", props, Vector3(-4.95, 0.0, 2.75), Vector3(0.0, 15.0, 0.0), Vector3.ONE, "YardBarrelW")
	GlbLoader.instantiate_glb("prop_crate.glb", props, Vector3(-4.85, 0.0, 3.60), Vector3(0.0, -10.0, 0.0), Vector3.ONE, "YardCrateW")
	GlbLoader.instantiate_glb("prop_barrel.glb", props, Vector3(4.85, 0.0, 3.25), Vector3(0.0, 42.0, 0.0), Vector3.ONE, "YardBarrelE")
	GlbLoader.instantiate_glb("bamboo_cluster.glb", props, Vector3(7.15, 0.0, -0.35), Vector3(0.0, 25.0, 0.0), Vector3.ONE * 0.92, "MoonGateBamboo1")
	GlbLoader.instantiate_glb("bamboo_cluster.glb", props, Vector3(6.95, 0.0, 1.35), Vector3(0.0, 140.0, 0.0), Vector3.ONE * 0.85, "MoonGateBamboo2")

	# 院中练功木桩（复用 wood_dummy 精灵与法线，严格 0.0175 m/px & foot_y=92）
	_build_wuguan_training_dummy()

	# 出口门墩地面微光提示环
	_build_exit_beacon(Vector3(0.0, 0.02, 4.15), "出门 · 洛阳广场")

	# 院落 3D 物理碰撞
	_add_box_col(Vector3(0.0, -0.15, 0.0), Vector3(13.0, 0.3, 10.6), "Floor")
	_add_box_col(Vector3(-5.78, 1.4, 0.0), Vector3(0.55, 2.8, 9.6), "WallW")
	_add_box_col(Vector3(5.78, 1.4, 0.0), Vector3(0.55, 2.8, 9.6), "WallE")
	_add_box_col(Vector3(0.0, 1.4, -4.35), Vector3(12.2, 2.8, 0.6), "WallN")
	_add_box_col(Vector3(0.0, 1.4, 4.65), Vector3(12.2, 2.8, 0.55), "WallS")
	# 兵器架、石锁、木桶木箱与练功木桩碰撞
	_add_box_col(Vector3(-4.55, 0.9, -0.55), Vector3(0.85, 1.8, 2.35), "ColWeaponRackW")
	_add_box_col(Vector3(4.55, 0.9, -2.55), Vector3(0.85, 1.8, 2.35), "ColWeaponRackE")
	_add_box_col(Vector3(-3.85, 0.35, 1.80), Vector3(1.15, 0.7, 0.95), "ColStoneLocks")
	_add_cyl_col(Vector3(-4.95, 0.0, 2.75), 0.45, 1.2, "ColBarrelW")
	_add_box_col(Vector3(-4.85, 0.45, 3.60), Vector3(0.95, 0.9, 0.95), "ColCrateW")
	_add_cyl_col(Vector3(4.85, 0.0, 3.25), 0.45, 1.2, "ColBarrelE")
	_add_cyl_col(Vector3(WUGUAN_DUMMY_POS.x, 0.0, WUGUAN_DUMMY_POS.z), 0.52, 1.5, "ColTrainingDummy")
	# 敞廊廊柱防穿模
	for px in [-3.8, -1.45, 1.45, 3.8]:
		_add_cyl_col(Vector3(px, 0.24, -3.25), 0.24, 2.8, "ColPillar")

	# 暖光灯笼点光源
	_add_warm_light(Vector3(-2.55, 2.75, -2.95), Color(1.0, 0.72, 0.42), 1.65, 5.8)
	_add_warm_light(Vector3(2.55, 2.75, -2.95), Color(1.0, 0.72, 0.42), 1.65, 5.8)
	_add_warm_light(Vector3(0.0, 1.35, 3.85), Color(1.0, 0.74, 0.46), 0.95, 4.6)

	# 院中木桩试手交互点
	interactive_points.append({
		"id": "wuguan_dummy",
		"prompt": "木桩试手 · 演武切磋",
		"pos": Vector3(WUGUAN_DUMMY_POS.x, 0.0, WUGUAN_DUMMY_POS.z),
		"radius": 1.65,
	})


func _build_wuguan_training_dummy() -> void:
	dummy_node = Node3D.new()
	dummy_node.name = "WuguanTrainingDummy"
	dummy_node.position = WUGUAN_DUMMY_POS
	add_child(dummy_node)

	var mi := MeshInstance3D.new()
	mi.name = "DummySprite"
	var q := QuadMesh.new()
	q.size = Vector2(64.0 * PlayerController.PIXEL_SIZE, 96.0 * PlayerController.PIXEL_SIZE)
	mi.mesh = q
	mi.position = Vector3(0.0, PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE, 0.0)
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pixel_sprite_normal.gdshader") as Shader
	mat.set_shader_parameter("albedo_tex", TextureLoader.load_tex("wood_dummy_sheet.png"))
	mat.set_shader_parameter("normal_tex", TextureLoader.load_tex("wood_dummy_normal.png"))
	mat.set_shader_parameter("grid_size", Vector2(4.0, 4.0))
	mat.set_shader_parameter("frame_coords", Vector2(0.0, 1.0)) # 朝向左侧院心与侠客
	mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
	mat.set_shader_parameter("normal_depth", 1.05)
	mat.set_shader_parameter("roughness_val", 0.85)
	mat.set_shader_parameter("specular_val", 0.12)
	mi.material_override = mat
	dummy_node.add_child(mi)

	var lbl := Label3D.new()
	lbl.name = "DummyLabel"
	lbl.text = "演武木桩"
	lbl.position = Vector3(0.0, 1.48, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lbl.font_size = 18
	lbl.pixel_size = 0.0050
	lbl.modulate = Color(0.95, 0.86, 0.56, 0.95)
	lbl.outline_modulate = Color(0.08, 0.09, 0.09, 0.95)
	lbl.outline_size = 6
	lbl.layers = WaterSystem.LAYER_MAIN_ONLY
	dummy_node.add_child(lbl)


# ====================================================================== 2. 洛水客栈 · 大堂
func _build_inn_hall() -> void:
	var arch := Node3D.new()
	arch.name = "InnArchitecture"
	add_child(arch)
	GlbLoader.instantiate_glb("ly_int_inn_hall.glb", arch, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "InnHallShell")
	# 客栈大堂粉墙与木地板引入克制冷灰/中性暖木平衡，对齐 AGENTS.md 第 3 节低饱和国风色调
	_apply_inn_cool_neutral_balance(arch)

	var props := Node3D.new()
	props.name = "InnProps"
	add_child(props)

	# 4 组客栈木桌凳（留出中央宽通道与柜台/楼梯通道）
	var tables := [
		["InnTableSet1", Vector3(-3.55, 0.0, 1.40), 0.0],
		["InnTableSet2", Vector3(-1.25, 0.0, 1.30), 90.0],
		["InnTableSet3", Vector3(2.25, 0.0, 1.45), 0.0],
		["InnTableSet4", Vector3(1.15, 0.0, -0.95), 180.0],
	]
	for t: Array in tables:
		GlbLoader.instantiate_glb("ly_int_inn_table_set.glb", props, t[1], Vector3(0.0, float(t[2]), 0.0), Vector3.ONE, str(t[0]))
		_add_box_col((t[1] as Vector3) + Vector3(0.0, 0.45, 0.0), Vector3(1.42, 0.90, 1.42), str(t[0]))

	# 复用酒桶与货箱丰富客栈角落
	GlbLoader.instantiate_glb("prop_barrel.glb", props, Vector3(-4.65, 0.0, -0.45), Vector3(0.0, 22.0, 0.0), Vector3.ONE, "InnBarrelW")
	GlbLoader.instantiate_glb("prop_crate.glb", props, Vector3(4.50, 0.0, 2.95), Vector3(0.0, -14.0, 0.0), Vector3.ONE, "InnCrateSE")

	_build_exit_beacon(Vector3(0.0, 0.02, 3.55), "出门 · 洛阳广场")

	# 室内 3D 物理碰撞
	_add_box_col(Vector3(0.0, -0.15, 0.0), Vector3(11.6, 0.3, 8.8), "Floor")
	_add_box_col(Vector3(-5.32, 1.8, 0.0), Vector3(0.45, 3.6, 8.2), "WallW")
	_add_box_col(Vector3(5.32, 1.8, 0.0), Vector3(0.45, 3.6, 8.2), "WallE")
	_add_box_col(Vector3(0.0, 1.8, -3.92), Vector3(11.2, 3.6, 0.45), "WallN")
	_add_box_col(Vector3(0.0, 1.8, 3.92), Vector3(11.2, 3.6, 0.45), "WallS")
	# L 形柜台与酒坛墙
	_add_box_col(Vector3(-2.58, 1.1, -2.72), Vector3(4.20, 2.2, 2.08), "ColInnCounter")
	# 东北楼梯与二楼封梯区
	_add_box_col(Vector3(4.08, 1.4, -1.75), Vector3(2.05, 2.8, 4.10), "ColInnStairs")
	_add_cyl_col(Vector3(2.08, 0.0, -2.50), 0.22, 2.2, "ColStairPillar")
	_add_cyl_col(Vector3(-4.65, 0.0, -0.45), 0.45, 1.2, "ColInnBarrel")
	_add_box_col(Vector3(4.50, 0.45, 2.95), Vector3(0.95, 0.9, 0.95), "ColInnCrate")

	# 客栈大堂低饱和暖灯 + 门窗冷灰天光平衡（克制灯笼暖意，避免整片偏橙）
	_add_warm_light(Vector3(-2.55, 2.72, -1.95), Color(0.98, 0.84, 0.66), 1.15, 5.2)
	_add_warm_light(Vector3(0.95, 2.80, -1.50), Color(0.96, 0.86, 0.72), 1.05, 5.0)
	_add_warm_light(Vector3(-2.45, 2.35, 1.65), Color(0.96, 0.86, 0.74), 0.90, 4.8)
	_add_warm_light(Vector3(2.55, 2.35, 1.45), Color(0.96, 0.86, 0.74), 0.90, 4.8)
	_add_warm_light(Vector3(3.85, 2.50, -1.40), Color(0.96, 0.84, 0.68), 0.80, 4.2)
	# 门窗透入克制冷灰天光，中和暖木与粉墙色温
	_add_warm_light(Vector3(0.0, 2.65, 2.65), Color(0.76, 0.84, 0.90), 0.85, 7.2)
	_add_warm_light(Vector3(-4.45, 2.25, 0.25), Color(0.78, 0.85, 0.90), 0.65, 5.6)

	# 二楼楼梯封梯提示交互点
	interactive_points.append({
		"id": "inn_stairs_up",
		"prompt": "二楼客房（查看）",
		"pos": INN_STAIRS_POINT_POS,
		"radius": 1.35,
	})


# ====================================================================== 3. 洛邑书院 · 讲堂
func _build_shuyuan_hall() -> void:
	var arch := Node3D.new()
	arch.name = "ShuyuanArchitecture"
	add_child(arch)
	GlbLoader.instantiate_glb("ly_int_shuyuan_hall.glb", arch, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "ShuyuanHallShell")

	var props := Node3D.new()
	props.name = "ShuyuanProps"
	add_child(props)

	# 2 排 × 2 列书院木书案（中央留出 3.3m 宽敞书院中轴道直达讲席）
	var desks := [
		["ScholarDeskNW", Vector3(-2.35, 0.0, 0.15)],
		["ScholarDeskNE", Vector3(2.35, 0.0, 0.15)],
		["ScholarDeskSW", Vector3(-2.35, 0.0, 1.85)],
		["ScholarDeskSE", Vector3(2.35, 0.0, 1.85)],
	]
	for d: Array in desks:
		var pos: Vector3 = d[1]
		GlbLoader.instantiate_glb("ly_int_scholar_desk.glb", props, pos, Vector3.ZERO, Vector3.ONE, str(d[0]))
		_add_box_col(pos + Vector3(0.0, 0.38, 0.16), Vector3(1.38, 0.76, 0.92), str(d[0]))

	_build_exit_beacon(Vector3(0.0, 0.02, 3.55), "出门 · 洛阳广场")

	# 室内 3D 物理碰撞
	_add_box_col(Vector3(0.0, -0.15, 0.0), Vector3(11.6, 0.3, 8.8), "Floor")
	_add_box_col(Vector3(-5.32, 1.8, 0.0), Vector3(0.45, 3.6, 8.2), "WallW")
	_add_box_col(Vector3(5.32, 1.8, 0.0), Vector3(0.45, 3.6, 8.2), "WallE")
	_add_box_col(Vector3(0.0, 1.8, -3.92), Vector3(11.2, 3.6, 0.45), "WallN")
	_add_box_col(Vector3(0.0, 1.8, 3.92), Vector3(11.2, 3.6, 0.45), "WallS")
	# 6 座书架 + 墨竹屏风 + 讲席书案
	_add_box_col(Vector3(-4.02, 1.35, -3.48), Vector3(1.75, 2.7, 0.65), "ColShelfNW")
	_add_box_col(Vector3(4.02, 1.35, -3.48), Vector3(1.75, 2.7, 0.65), "ColShelfNE")
	_add_box_col(Vector3(-4.84, 1.35, -1.78), Vector3(0.65, 2.7, 1.85), "ColShelfW1")
	_add_box_col(Vector3(-4.84, 1.35, 1.88), Vector3(0.65, 2.7, 1.85), "ColShelfW2")
	_add_box_col(Vector3(4.84, 1.35, -1.78), Vector3(0.65, 2.7, 1.85), "ColShelfE1")
	_add_box_col(Vector3(4.84, 1.35, 1.88), Vector3(0.65, 2.7, 1.85), "ColShelfE2")
	_add_box_col(Vector3(0.0, 1.25, -3.25), Vector3(3.70, 2.3, 0.35), "ColBambooScreen")
	_add_box_col(Vector3(0.0, 0.72, -2.26), Vector3(1.75, 1.0, 0.68), "ColLecternDesk")

	# 书院清雅温润天光 + 纸灯笼补光（略高于客栈亮度，偏暖象牙白）
	_add_warm_light(Vector3(0.0, 2.85, -2.15), Color(1.0, 0.92, 0.78), 2.15, 7.6)
	_add_warm_light(Vector3(-2.85, 2.65, 0.55), Color(1.0, 0.90, 0.74), 1.75, 6.8)
	_add_warm_light(Vector3(2.85, 2.65, 0.55), Color(1.0, 0.90, 0.74), 1.75, 6.8)
	_add_warm_light(Vector3(0.0, 2.40, 2.15), Color(0.98, 0.92, 0.80), 1.55, 6.6)


# ====================================================================== 交互点回调（由 DialogueQuestManager 经 WorldRouter 调用）
func get_nearby_point(p: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for it: Dictionary in interactive_points:
		var ip: Vector3 = it["pos"]
		var d := Vector2(p.x - ip.x, p.z - ip.z).length()
		if d <= float(it["radius"]) and d < best_d:
			best_d = d
			best = it
	return best


func interact_point(point_id: String) -> bool:
	if point_id == "wuguan_dummy":
		wuguan_spar_requested.emit()
		return true
	if point_id == "inn_stairs_up":
		toast_requested.emit("二楼雅间尚在修葺，暂未开放（可先向大堂掌柜住店歇息）。")
		return true
	return false


func set_encounter_cleared(_encounter_id: String, _cleared: bool) -> void:
	pass


# ====================================================================== 辅助构造
func _build_exit_beacon(pos: Vector3, _text: String) -> void:
	exit_beacon_node = Node3D.new()
	exit_beacon_node.name = "ExitDoorBeacon"
	exit_beacon_node.position = pos
	add_child(exit_beacon_node)

	var ring := MeshInstance3D.new()
	ring.name = "ExitGroundRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.44
	torus.outer_radius = 0.52
	torus.rings = 18
	torus.ring_segments = 8
	ring.mesh = torus
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.90, 0.80, 0.48, 0.50)
	ring.material_override = rmat
	ring.scale = Vector3(1.0, 0.22, 1.0)
	ring.layers = WaterSystem.LAYER_MAIN_ONLY
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	exit_beacon_node.add_child(ring)


func _add_warm_light(pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.name = "InteriorLight_%d" % interior_lights.size()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.45
	l.shadow_enabled = false
	add_child(l)
	interior_lights.append(l)


func _add_box_col(center: Vector3, size: Vector3, tag: String) -> void:
	var cs := CollisionShape3D.new()
	cs.name = "Col_%s_%d" % [tag, collision_body.get_child_count()]
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	collision_body.add_child(cs)


func _add_cyl_col(base_pos: Vector3, radius: float, height: float, tag: String) -> void:
	var cs := CollisionShape3D.new()
	cs.name = "Col_%s_%d" % [tag, collision_body.get_child_count()]
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	cs.position = base_pos + Vector3(0.0, height * 0.5, 0.0)
	collision_body.add_child(cs)


func _apply_inn_cool_neutral_balance(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(si)
			if mat == null:
				continue
			var rname := mat.resource_name.to_lower()
			if mat is ShaderMaterial:
				var src_sm := mat as ShaderMaterial
				var role := int(src_sm.get_shader_parameter("surface_role"))
				var alb_tex: Variant = src_sm.get_shader_parameter("albedo_tex")
				var tpath := str(alb_tex.resource_path).to_lower() if alb_tex is Texture2D else ""
				var tint := Color(-1.0, -1.0, -1.0, 1.0)
				if role == 5 or tpath.contains("plaster") or rname.contains("plaster"):
					# 粉墙引入柔和冷灰调，还原宋明客栈素雅白灰壁面
					tint = Color(0.86, 0.90, 0.93, 1.0)
				elif tpath.contains("inn_floor") or rname.contains("inn_floor"):
					# 客栈木地板压低橙红彩度，转为沉稳中性灰胡桃木
					tint = Color(0.76, 0.82, 0.88, 1.0)
				elif role == 4 or tpath.contains("wood") or rname.contains("wood"):
					# 梁柱与柜台木件微调中性暖木，避免叠加灯笼光偏橙
					tint = Color(0.84, 0.87, 0.90, 1.0)
				if tint.r >= 0.0:
					var sm := src_sm.duplicate() as ShaderMaterial
					sm.set_shader_parameter("albedo_color", tint)
					mi.set_surface_override_material(si, sm)


func _collect_materials() -> void:
	var seen := {}
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for si in range(mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var sm := mi.get_active_material(si) as ShaderMaterial
			if sm == null or sm.shader == null or seen.has(sm):
				continue
			seen[sm] = true
			if sm.shader.resource_path.contains("world_season_pbr"):
				region_world_mats.append(sm)
			elif GlbLoader.get_vegetation_materials().has(sm):
				region_veg_mats.append(sm)
