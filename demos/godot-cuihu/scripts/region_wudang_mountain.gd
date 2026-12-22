class_name RegionWudangMountain
extends Node3D

## S05 武当山门场景（Phase 3A 看板 #13）：
## 贯通五大核心区域：
##   1. 九曲松道（入口山门牌坊、道旗、古松与逐级而上青石阶）
##   2. 太极广场（中心白石阴阳太极八卦拼花与八角石栏，4 向敞开互通）
##   3. 玉虚宫（正北高台双檐歇山大殿、「玉虚宫」黑底金字匾额、暖光窗格与香炉）
##   4. 武当丹房（东侧敞廊丹房、铜质三足八卦炼丹炉、燃烬炉火与百草药架）
##   5. 悬崖静室（西侧临崖六角问道亭、飞瀑流泉与云海飘雾）
## 高度复用既有 cliff_kit / bamboo_cluster / shrub_kit / shore_rock_kit / waterfall / water_mist，
## 并接入 AtmosphereSystem 四季天气联动（含室内防雪排斥盒）与精准分层 3D 物理碰撞。

# Key world anchors (Godot Y-Up, front facing +Z)
const GATE_POS := Vector3(0.0, 0.65, 11.40)
const RETURN_PORTAL_POS := Vector3(0.0, 0.65, 12.60)
const SPAWN_GATE_POS := Vector3(0.0, 0.65, 10.10)

const TAIJI_CENTER := Vector3(0.0, 1.00, 0.0) # top walkable Y = 1.25
const TAIJI_TOP_Y := 1.25

const TAIJI_SIGN_POS := Vector3(2.35, 1.25, -2.75) # 太极广场东北角栏杆内侧，不挡太极图和上山石阶
const YUXU_POS := Vector3(0.0, 2.00, -12.00) # plinth top Y = 2.72
const YUXU_FORECOURT_Y := 2.00
const YUXU_FLOOR_Y := 2.72
const YUXU_INTERACT_POS := Vector3(0.0, 2.00, -7.25)

const ALCHEMY_POS := Vector3(10.0, 1.24, -0.60) # plinth top Y = 1.60
const ALCHEMY_COURTYARD_Y := 1.25
const ALCHEMY_FLOOR_Y := 1.60
const CAULDRON_WORLD_POS := Vector3(10.0, 1.60, 1.02)

const PAVILION_POS := Vector3(-9.80, 1.24, 0.20) # base top Y = 1.56
const PAVILION_FLOOR_Y := 1.56

# Dry shelter exclusion box covering Yuxu Hall main interior & front eaves
const YUXU_SHELTER_MIN := Vector3(-3.90, 2.00, -14.40)
const YUXU_SHELTER_MAX := Vector3(3.90, 6.20, -9.20)

var region_world_mats: Array[ShaderMaterial] = []
var region_veg_mats: Array[ShaderMaterial] = []
## 会挡住侠客的东西：走到后面时淡出。山门又宽又高，脚边一圈地面也要露出来；松竹和能走进去的屋子只看上半身，
## 免得站在屋里被栏杆挡住脚就整栋消失
const OCCLUDERS_WIDE := ["WD_GatePaifang", "WD_BannerGateL", "WD_BannerGateR"]
const OCCLUDERS_BODY := ["WD_AlchemyRoom", "WD_CliffPavilion", "WD_YuxuHall", "WDPine_*", "WDBamboo_*", "SceneSign_*"]
const SAMPLES_BODY := [Vector3(0.0, 0.8, 0.0), Vector3(0.0, 1.3, 0.0)]
const SAMPLES_WIDE := [Vector3(0.0, 0.2, 0.0), Vector3(0.0, 0.8, 0.0), Vector3(0.0, 1.3, 0.0), Vector3(-1.2, 0.1, 0.0), Vector3(1.2, 0.1, 0.0), Vector3(0.0, 0.1, 1.6)]

var player: PlayerController = null
var _occluder_fader: OccluderFader = null
var _occlusion_entries: Array[Dictionary] = []
var collision_root: StaticBody3D
var waterfall_mat: ShaderMaterial
var mist_mats: Array[ShaderMaterial] = []
var wudang_lights: Array[OmniLight3D] = []
var _world_shader: Shader = null


static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	# 1. Nine-Bend Pine Path Entrance terrace (Z in [8.4, 13.6], X in [-4.2, 4.2])
	if p.x >= -4.2 and p.x <= 4.2 and p.y >= 8.4 and p.y <= 13.6:
		return 0.65

	# 2. Lower stone stairs rising from Entrance (Z=8.4, Y=0.65) -> Taiji South (Z=4.9, Y=1.25)
	if p.x >= -2.1 and p.x <= 2.1 and p.y >= 4.8 and p.y <= 8.4:
		var t := clampf((8.4 - p.y) / 3.6, 0.0, 1.0)
		return lerpf(0.65, TAIJI_TOP_Y, t)

	# 3. Core Taiji Plaza octagon approximation (X in [-4.9, 4.9], Z in [-5.1, 5.1])
	if p.x >= -4.9 and p.x <= 4.9 and p.y >= -5.1 and p.y <= 5.1:
		return TAIJI_TOP_Y

	# 4. Grand north approach stairs: Taiji North (Z=-4.8, Y=1.25) -> Yuxu Forecourt (Z=-6.6, Y=2.00)
	if p.x >= -2.2 and p.x <= 2.2 and p.y >= -6.6 and p.y <= -4.8:
		var t := clampf((-4.8 - p.y) / 1.8, 0.0, 1.0)
		return lerpf(TAIJI_TOP_Y, YUXU_FORECOURT_Y, t)

	# 5. Yuxu Forecourt terrace (X in [-5.6, 5.6], Z in [-9.6, -6.5])
	if p.x >= -5.6 and p.x <= 5.6 and p.y >= -9.6 and p.y <= -6.5:
		# Front Yuxu Hall stairs (X in [-1.55, 1.55], Z in [-9.4, -8.1]) rising 2.00 -> 2.72
		if p.x >= -1.55 and p.x <= 1.55 and p.y >= -9.4 and p.y <= -8.1:
			var ts := clampf((-8.1 - p.y) / 1.3, 0.0, 1.0)
			return lerpf(YUXU_FORECOURT_Y, YUXU_FLOOR_Y, ts)
		return YUXU_FORECOURT_Y

	# 6. Yuxu Hall elevated porch veranda (X in [-4.6, 4.6], Z in [-10.9, -9.3])
	if p.x >= -4.6 and p.x <= 4.6 and p.y >= -10.9 and p.y <= -9.3:
		return YUXU_FLOOR_Y

	# 7. East walkway & Alchemy Room courtyard
	if p.x >= 4.5 and p.x <= 7.0 and p.y >= -1.6 and p.y <= 1.6:
		return ALCHEMY_COURTYARD_Y
	if p.x >= 6.4 and p.x <= 13.6 and p.y >= -3.2 and p.y <= 3.6:
		# Step up onto Alchemy plinth (X in [6.8, 13.2], Z in [-2.8, 2.2])
		if p.x >= 6.8 and p.x <= 13.2 and p.y >= -2.8 and p.y <= 2.2:
			return ALCHEMY_FLOOR_Y
		# Small front step ramp at Z in [2.15, 2.65], X in [8.6, 11.4]
		if p.x >= 8.6 and p.x <= 11.4 and p.y >= 2.15 and p.y <= 2.65:
			var ta := clampf((2.65 - p.y) / 0.50, 0.0, 1.0)
			return lerpf(ALCHEMY_COURTYARD_Y, ALCHEMY_FLOOR_Y, ta)
		return ALCHEMY_COURTYARD_Y

	# 8. West Cliff Causeway & Cliff Pavilion
	if p.x >= -7.7 and p.x <= -4.5 and p.y >= -1.3 and p.y <= 1.6:
		if p.x <= -7.1:
			var tp := clampf((-7.1 - p.x) / 0.6, 0.0, 1.0)
			return lerpf(TAIJI_TOP_Y, PAVILION_FLOOR_Y, tp)
		return TAIJI_TOP_Y
	if p.x >= -12.1 and p.x <= -7.5 and p.y >= -2.1 and p.y <= 2.5:
		return PAVILION_FLOOR_Y

	return -999.0


func build() -> Dictionary:
	name = "Region_S05_WudangMountain"
	_world_shader = load("res://shaders/world_season_pbr.gdshader") as Shader

	var mat_stone := _make_region_world_mat("stone_block", 3, TextureLoader.pixel_uv_scale_for("stone_block"), Color(0.76, 0.79, 0.78), 0.88)
	var mat_cobble := _make_region_world_mat("cobble", 3, TextureLoader.pixel_uv_scale_for("cobble"), Color(0.74, 0.78, 0.76), 0.90)
	var mat_grass := _make_region_world_mat("grass", 1, TextureLoader.pixel_uv_scale_for("grass"), Color(0.76, 0.84, 0.78), 0.92)
	var mat_cliff := _make_region_world_mat("cliff", 7, TextureLoader.pixel_uv_scale_for("cliff"), Color(0.60, 0.66, 0.68), 0.94)
	var mat_white := _make_region_world_mat("plaster", 3, TextureLoader.pixel_uv_scale_for("plaster"), Color(0.84, 0.86, 0.85), 0.84)

	region_world_mats = [mat_stone, mat_cobble, mat_grass, mat_cliff, mat_white]

	_build_terraces_and_walkways(mat_stone, mat_cobble, mat_grass, mat_cliff, mat_white)
	_build_hero_landmarks()
	_build_cliffs_waterfall_and_cloud_sea()
	_build_nature_pines_and_bamboo()
	_build_warm_lights_and_markers()
	_build_collisions()

	region_veg_mats = GlbLoader.get_vegetation_materials().duplicate()

	return {
		"world_materials": region_world_mats,
		"veg_materials": region_veg_mats,
		"collision_body": collision_root,
		"shelter_min": YUXU_SHELTER_MIN,
		"shelter_max": YUXU_SHELTER_MAX,
	}


func _make_region_world_mat(prefix: String, role: int, uv_scale: Vector3, tint: Color, roughness_v: float) -> ShaderMaterial:
	var wm := ShaderMaterial.new()
	wm.resource_name = "wd_tri_" + prefix
	wm.shader = _world_shader
	wm.set_shader_parameter("surface_role", role)
	wm.set_shader_parameter("albedo_color", tint)
	var a_tex := TextureLoader.load_tex(prefix + "_albedo.png")
	if a_tex != null:
		wm.set_shader_parameter("albedo_tex", a_tex)
		wm.set_shader_parameter("has_albedo_tex", 1.0)
	else:
		wm.set_shader_parameter("has_albedo_tex", 0.0)
	var n_tex := TextureLoader.load_tex(prefix + "_normal.png")
	if n_tex != null:
		wm.set_shader_parameter("normal_tex", n_tex)
		wm.set_shader_parameter("has_normal_tex", 1.0)
		wm.set_shader_parameter("normal_scale", 0.85)
	else:
		wm.set_shader_parameter("has_normal_tex", 0.0)
	var r_tex := TextureLoader.load_tex(prefix + "_roughness.png")
	if r_tex != null:
		wm.set_shader_parameter("roughness_tex", r_tex)
		wm.set_shader_parameter("has_roughness_tex", 1.0)
		wm.set_shader_parameter("roughness_channel_mask", Vector4(1.0, 0.0, 0.0, 0.0))
	else:
		wm.set_shader_parameter("has_roughness_tex", 0.0)
	wm.set_shader_parameter("roughness_val", roughness_v)
	wm.set_shader_parameter("has_metallic_tex", 0.0)
	wm.set_shader_parameter("metallic_val", 0.0)
	wm.set_shader_parameter("use_triplanar", 1.0)
	wm.set_shader_parameter("uv1_scale", uv_scale)
	wm.set_shader_parameter("shelter_min", YUXU_SHELTER_MIN)
	wm.set_shader_parameter("shelter_max", YUXU_SHELTER_MAX)
	return wm


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "Box", layer_mask: int = WaterSystem.LAYER_ABOVE_WATER) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.layers = layer_mask
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if layer_mask == WaterSystem.LAYER_ABOVE_WATER else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_terraces_and_walkways(mat_stone: Material, mat_cobble: Material, mat_grass: Material, mat_cliff: Material, mat_white: Material) -> void:
	var terrain := Node3D.new()
	terrain.name = "WudangTerraces"
	add_child(terrain)

	# 1. Nine-Bend Pine Path Entrance Terrace (top Y = 0.65)
	_add_box(terrain, Vector3(0.0, 0.335, 11.00), Vector3(8.6, 0.63, 5.4), mat_cobble, Vector3.ZERO, "GateTerrace")
	_add_box(terrain, Vector3(0.0, -0.58, 11.00), Vector3(9.4, 1.24, 6.2), mat_cliff, Vector3.ZERO, "GateCliffBase", WaterSystem.LAYER_MAIN_ONLY)
	# Flanking grassy ledges beside the mountain gate
	_add_box(terrain, Vector3(-5.8, 0.30, 10.6), Vector3(3.6, 0.62, 5.6), mat_grass, Vector3.ZERO, "GateGrassW")
	_add_box(terrain, Vector3(5.8, 0.30, 10.6), Vector3(3.6, 0.62, 5.6), mat_grass, Vector3.ZERO, "GateGrassE")

	# 2. Central Taiji Foundation Pillar (supports wd_taiji_plaza.glb seated at Y = 1.00)
	_add_box(terrain, Vector3(0.0, 0.49, 0.0), Vector3(9.4, 1.02, 9.4), mat_cliff, Vector3.ZERO, "TaijiCliffBase")
	_add_box(terrain, Vector3(0.0, -0.68, 0.0), Vector3(10.4, 1.38, 10.4), mat_cliff, Vector3.ZERO, "TaijiUnderBase", WaterSystem.LAYER_MAIN_ONLY)

	# 3. Lower Approach Stone Stair Base (Z in [4.9, 8.5], gently sloped visual bed matching WD_StoneStair!)
	for s in range(6):
		var t := float(s + 1) / 6.0
		var sy := 0.65 + t * 0.60
		var sz := 8.5 - (float(s) + 0.5) * 0.60
		_add_box(terrain, Vector3(0.0, sy * 0.5, sz), Vector3(4.2, sy, 0.64), mat_stone, Vector3.ZERO, "LowerStair_%d" % s)

	# 4. Grand North Approach Stairs (Taiji Y=1.25 -> Yuxu Forecourt Y=2.00)
	for s in range(5):
		var t := float(s + 1) / 5.0
		var sy := 1.25 + t * 0.75
		var sz := -4.8 - (float(s) + 0.5) * 0.36
		_add_box(terrain, Vector3(0.0, sy * 0.5, sz), Vector3(4.2, sy, 0.40), mat_stone, Vector3.ZERO, "NorthStair_%d" % s)
		if s == 0:
			_add_box(terrain, Vector3(-2.22, 1.62, -5.70), Vector3(0.28, 0.85, 2.05), mat_white, Vector3.ZERO, "NorthCheekL")
			_add_box(terrain, Vector3(2.22, 1.62, -5.70), Vector3(0.28, 0.85, 2.05), mat_white, Vector3.ZERO, "NorthCheekR")

	# 5. Yuxu Hall North High Terrace (top Y = 2.00, X in [-6.2, 6.2], Z in [-15.2, -6.5])
	_add_box(terrain, Vector3(0.0, 1.00, -10.85), Vector3(12.6, 2.00, 8.8), mat_stone, Vector3.ZERO, "YuxuTerraceTop")
	_add_box(terrain, Vector3(0.0, 0.52, -10.85), Vector3(13.4, 1.10, 9.4), mat_cliff, Vector3.ZERO, "YuxuCliffBase")
	# Forecourt white-stone parapet walls flanking grand north stairs
	_add_box(terrain, Vector3(-4.2, 2.34, -6.60), Vector3(3.8, 0.68, 0.22), mat_white, Vector3.ZERO, "YuxuForeWallL")
	_add_box(terrain, Vector3(4.2, 2.34, -6.60), Vector3(3.8, 0.68, 0.22), mat_white, Vector3.ZERO, "YuxuForeWallR")

	# 6. East Walkway & Alchemy Room Courtyard Terrace (top Y = 1.24)
	_add_box(terrain, Vector3(5.8, 0.62, 0.0), Vector3(2.8, 1.24, 3.2), mat_stone, Vector3.ZERO, "EastWalkway")
	_add_box(terrain, Vector3(10.0, 0.62, 0.2), Vector3(7.4, 1.24, 7.2), mat_cobble, Vector3.ZERO, "AlchemyCourtyard")
	_add_box(terrain, Vector3(10.0, -0.58, 0.2), Vector3(8.2, 1.24, 8.0), mat_cliff, Vector3.ZERO, "AlchemyUnderBase", WaterSystem.LAYER_MAIN_ONLY)
	# Side parapet along walkway edges
	_add_box(terrain, Vector3(5.8, 1.48, -1.55), Vector3(2.6, 0.48, 0.18), mat_white, Vector3.ZERO, "EastWalkRailN")
	_add_box(terrain, Vector3(5.8, 1.48, 1.55), Vector3(2.6, 0.48, 0.18), mat_white, Vector3.ZERO, "EastWalkRailS")

	# 7. West Cliff Causeway & Cliff Pavilion Promontory Pillar (top Y = 1.24)
	_add_box(terrain, Vector3(-6.1, 0.62, 0.2), Vector3(3.4, 1.24, 2.8), mat_stone, Vector3.ZERO, "WestCauseway")
	_add_box(terrain, Vector3(-9.8, 0.62, 0.2), Vector3(4.9, 1.24, 4.9), mat_cliff, Vector3.ZERO, "PavilionCliffTop")
	_add_box(terrain, Vector3(-9.8, -0.78, 0.2), Vector3(5.4, 1.60, 5.4), mat_cliff, Vector3.ZERO, "PavilionCliffDeep", WaterSystem.LAYER_MAIN_ONLY)
	_add_box(terrain, Vector3(-6.1, 1.48, -1.15), Vector3(3.1, 0.48, 0.18), mat_white, Vector3.ZERO, "WestCauseRailN")
	_add_box(terrain, Vector3(-6.1, 1.48, 1.55), Vector3(3.1, 0.48, 0.18), mat_white, Vector3.ZERO, "WestCauseRailS")


func _build_hero_landmarks() -> void:
	var landmarks := Node3D.new()
	landmarks.name = "WudangLandmarks"
	add_child(landmarks)

	# 1. Core Taiji Plaza
	GlbLoader.instantiate_glb("wd_taiji_plaza.glb", landmarks, TAIJI_CENTER, Vector3.ZERO, Vector3.ONE, "WD_TaijiPlaza")

	# 2. Yuxu Hall (玉虚宫) on northern high terrace facing +Z
	GlbLoader.instantiate_glb("wd_yuxu_hall.glb", landmarks, YUXU_POS, Vector3.ZERO, Vector3.ONE, "WD_YuxuHall")

	# 3. Alchemy Room (武当丹房) on eastern courtyard facing +Z (cauldron crystal clear!)
	GlbLoader.instantiate_glb("wd_alchemy_room.glb", landmarks, ALCHEMY_POS, Vector3.ZERO, Vector3.ONE, "WD_AlchemyRoom")

	# 4. Cliff Pavilion (悬崖静室/云崖问道亭) overlooking western cliff waterfall & cloud sea
	GlbLoader.instantiate_glb("wd_cliff_pavilion.glb", landmarks, PAVILION_POS, Vector3.ZERO, Vector3.ONE, "WD_CliffPavilion")

	# 5. Nine-Bend Pine Path Entrance Stone Paifang Archway & flanking Taoist Banners
	GlbLoader.instantiate_kit_part("wd_pine_steps.glb", "WD_GatePaifang", landmarks, GATE_POS, Vector3.ZERO, Vector3.ONE, "WD_GatePaifang")
	GlbLoader.instantiate_kit_part("wd_pine_steps.glb", "WD_TaoBanner", landmarks, Vector3(-3.35, 0.65, 10.60), Vector3(0, 12, 0), Vector3.ONE, "WD_BannerGateL")
	GlbLoader.instantiate_kit_part("wd_pine_steps.glb", "WD_TaoBanner", landmarks, Vector3(3.25, 0.65, 10.60), Vector3(0, -12, 0), Vector3.ONE, "WD_BannerGateR")
	GlbLoader.instantiate_kit_part("wd_pine_steps.glb", "WD_TaoBanner", landmarks, Vector3(-4.55, 2.00, -7.25), Vector3(0, 18, 0), Vector3.ONE, "WD_BannerYuxuL")
	GlbLoader.instantiate_kit_part("wd_pine_steps.glb", "WD_TaoBanner", landmarks, Vector3(4.35, 2.00, -7.25), Vector3(0, -18, 0), Vector3.ONE, "WD_BannerYuxuR")

	# Subtle prop fences flanking entrance grass ledges (reusing prop_fence_seg.glb!)
	GlbLoader.instantiate_glb("prop_fence_seg.glb", landmarks, Vector3(-4.5, 0.65, 12.6), Vector3(0, 12, 0), Vector3.ONE, "GateFenceW")
	GlbLoader.instantiate_glb("prop_fence_seg.glb", landmarks, Vector3(4.5, 0.65, 12.6), Vector3(0, -12, 0), Vector3.ONE, "GateFenceE")


func _build_cliffs_waterfall_and_cloud_sea() -> void:
	var backdrop := Node3D.new()
	backdrop.name = "WudangCliffsAndClouds"
	add_child(backdrop)

	# 1. Reused monumental mountain cliffs framing Yuxu Hall & the western waterfall gorge
	var cliff_specs := [
		["Cliff_Left", Vector3(-16.2, -0.4, -7.8), Vector3(0, 22, 0), Vector3(1.50, 1.55, 1.35)],
		["Cliff_Gorge", Vector3(-14.6, 0.2, -13.0), Vector3(0, 32, 0), Vector3(1.45, 1.65, 1.40)],
		["Cliff_Right", Vector3(-7.6, 0.6, -16.8), Vector3(0, -6, 0), Vector3(1.55, 1.62, 1.32)],
		["Cliff_Left", Vector3(6.8, 0.6, -16.6), Vector3(0, 8, 0), Vector3(1.52, 1.58, 1.30)],
		["Cliff_Right", Vector3(15.2, -0.2, -8.8), Vector3(0, -28, 0), Vector3(1.48, 1.52, 1.30)],
		["Cliff_Left", Vector3(15.8, -0.4, -1.6), Vector3(0, -68, 0), Vector3(1.25, 1.28, 1.18)],
		# Distant elevated ridge peaks behind Yuxu Hall
		["Cliff_Right", Vector3(-1.0, 2.2, -22.5), Vector3(0, 4, 0), Vector3(1.85, 1.95, 1.35)],
		["Cliff_Left", Vector3(11.5, 1.8, -20.8), Vector3(0, -14, 0), Vector3(1.65, 1.72, 1.30)],
	]
	var wf_parent: Node3D = null
	for i in range(cliff_specs.size()):
		var c: Array = cliff_specs[i]
		var inst := GlbLoader.instantiate_kit_part("cliff_kit.glb", c[0], backdrop, c[1], c[2], c[3], "WDCliff_%02d" % i)
		if i == 1:
			wf_parent = inst

	# 2. Reused animated Waterfall pouring behind/beside the Cliff Pavilion into the sea of clouds!
	var wf_shader := load("res://shaders/waterfall.gdshader") as Shader
	waterfall_mat = ShaderMaterial.new()
	waterfall_mat.shader = wf_shader
	var wf_mesh := MeshInstance3D.new()
	wf_mesh.name = "WDWaterfallRibbon"
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 8.6)
	wf_mesh.mesh = q
	wf_mesh.material_override = waterfall_mat
	wf_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if wf_parent != null:
		wf_mesh.position = Vector3(0.25, 3.8, 0.96)
		wf_mesh.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
		wf_parent.add_child(wf_mesh)
	else:
		wf_mesh.position = Vector3(-13.8, 3.6, -11.6)
		wf_mesh.rotation_degrees = Vector3(-8.0, 32.0, 0.0)
		backdrop.add_child(wf_mesh)

	# Waterfall plunge mist particles (Layer 2 main camera only)
	var wf_mist := GPUParticles3D.new()
	wf_mist.name = "WDWaterfallMist"
	wf_mist.layers = WaterSystem.LAYER_MAIN_ONLY
	wf_mist.amount = 38
	wf_mist.lifetime = 2.8
	var p_mat := ParticleProcessMaterial.new()
	p_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p_mat.emission_box_extents = Vector3(2.0, 0.4, 1.1)
	p_mat.direction = Vector3(0.25, 1.0, 0.35)
	p_mat.spread = 42.0
	p_mat.initial_velocity_min = 0.22
	p_mat.initial_velocity_max = 0.72
	p_mat.gravity = Vector3(0.0, -0.10, 0.0)
	p_mat.scale_min = 0.8
	p_mat.scale_max = 1.9
	wf_mist.process_material = p_mat
	var quad_p := QuadMesh.new()
	quad_p.size = Vector2(1.4, 1.4)
	var mp_mat := StandardMaterial3D.new()
	mp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mp_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mp_mat.albedo_color = Color(0.84, 0.89, 0.88, 0.34)
	quad_p.material = mp_mat
	wf_mist.draw_pass_1 = quad_p
	wf_mist.position = Vector3(-13.6, 0.45, -10.8)
	backdrop.add_child(wf_mist)

	# 3. Drifting Sea of Clouds around Cliff Pavilion & lower mountain abyss (reusing water_mist.gdshader on Layer 2!)
	var mist_shader := load("res://shaders/water_mist.gdshader") as Shader
	var cloud_patches := [
		[Vector3(-12.8, 0.35, -3.6), Vector2(13.5, 9.5), Vector3(-86, 12, 0), 1.35, Vector2(0.28, 0.14), 0.5],
		[Vector3(-11.2, 0.28, 4.8), Vector2(14.0, 9.0), Vector3(-88, -10, 0), 1.15, Vector2(0.32, 0.08), 1.9],
		[Vector3(-14.6, 0.52, -9.4), Vector2(11.0, 7.6), Vector3(-80, 22, 0), 1.45, Vector2(0.20, 0.65), 3.3],
		[Vector3(10.8, 0.24, 5.4), Vector2(12.0, 8.2), Vector3(-88, 8, 0), 0.95, Vector2(-0.22, 0.16), 4.7],
		[Vector3(12.6, 0.36, -6.4), Vector2(11.5, 8.0), Vector3(-86, -16, 0), 1.05, Vector2(-0.18, 0.22), 5.8],
		[Vector3(0.0, 0.68, -18.5), Vector2(28.0, 11.0), Vector3(-84, 0, 0), 1.25, Vector2(0.14, 0.04), 2.4],
	]
	for idx in range(cloud_patches.size()):
		var cfg: Array = cloud_patches[idx]
		var mm := ShaderMaterial.new()
		mm.shader = mist_shader
		mm.render_priority = 1
		mm.set_shader_parameter("mist_color", Color(0.84, 0.87, 0.85)) # 云白 #D6DCD8
		mm.set_shader_parameter("mist_opacity", 0.38)
		mm.set_shader_parameter("density_scale", float(cfg[3]))
		mm.set_shader_parameter("flow_dir", cfg[4])
		mm.set_shader_parameter("phase_seed", float(cfg[5]))
		mist_mats.append(mm)

		var mi := MeshInstance3D.new()
		mi.name = "WDCloudSea_%d" % idx
		var qm := QuadMesh.new()
		qm.size = cfg[1]
		mi.mesh = qm
		mi.material_override = mm
		mi.position = cfg[0]
		mi.rotation_degrees = cfg[2]
		mi.layers = WaterSystem.LAYER_MAIN_ONLY
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		backdrop.add_child(mi)


func _build_nature_pines_and_bamboo() -> void:
	var nature := Node3D.new()
	nature.name = "WudangPinesAndBamboo"
	add_child(nature)

	# 1. Iconic gnarled Wudang Ancient Pines (strictly clear of south camera line of sight!)
	var pine_specs := [
		[Vector3(-6.8, 0.62, 11.4), Vector3(0, 22, 0), Vector3(1.08, 1.12, 1.08)],
		[Vector3(5.6, 0.62, 10.6), Vector3(0, -145, 0), Vector3(1.04, 1.08, 1.04)],
		[Vector3(-4.8, 1.24, -4.6), Vector3(0, 38, 0), Vector3(0.95, 1.00, 0.95)],
		[Vector3(5.1, 1.24, -4.4), Vector3(0, -52, 0), Vector3(0.98, 1.02, 0.98)],
		[Vector3(-11.8, 1.24, -1.9), Vector3(0, 68, 0), Vector3(1.12, 1.16, 1.12)],
		[Vector3(12.8, 1.24, -2.5), Vector3(0, -28, 0), Vector3(1.06, 1.10, 1.06)],
		[Vector3(-6.0, 2.00, -11.4), Vector3(0, 14, 0), Vector3(1.18, 1.22, 1.18)],
		[Vector3(5.7, 2.00, -11.0), Vector3(0, -162, 0), Vector3(1.14, 1.18, 1.14)],
	]
	for i in range(pine_specs.size()):
		var p: Array = pine_specs[i]
		GlbLoader.instantiate_kit_part("wd_pine_steps.glb", "WD_AncientPine", nature, p[0], p[1], p[2], "WDPine_%02d" % i)

	# 平台外的松竹脚下垫石台（原来悬在水面上，任务 #40）：俯视轮廓、顶面高度
	var mat_crag := GroundBlend.make_material([], 9.0, 0.0)
	GroundBlend.add_rock(mat_crag, [], 0.25)
	region_world_mats.append(mat_crag)
	var crags := [
		[[-6.5, -6.3, -6.7, -4.2, -5.4, -3.5, -4.2, -3.9, -4.1, -6.0], 1.23],
		[[6.8, -6.2, 6.7, -4.0, 5.5, -3.3, 4.3, -3.7, 4.2, -5.9], 1.23],
		[[-9.2, -15.0, -9.0, -12.4, -7.6, -12.0, -6.2, -12.3, -6.2, -15.1], 1.97],
		[[9.2, -14.8, 9.3, -12.2, 7.8, -11.7, 6.2, -12.0, 6.2, -14.8], 1.97],
		[[-9.0, 11.6, -9.1, 9.3, -8.0, 8.8, -6.6, 9.0, -6.6, 11.6], 0.60],
		[[13.7, 11.0, 13.8, 8.7, 12.4, 8.1, 10.9, 8.5, 10.7, 10.4, 11.8, 11.2], 0.60],
	]
	for i in range(crags.size()):
		var flat: Array = crags[i][0]
		var outline := PackedVector2Array()
		for k in range(0, flat.size(), 2):
			outline.append(Vector2(flat[k], flat[k + 1]))
		var crag := MeshInstance3D.new()
		crag.name = "PlantCrag_%d" % i
		crag.mesh = GroundBlend.make_ledge(outline, -0.10, float(crags[i][1]), 80 + i)
		crag.material_override = mat_crag
		crag.layers = WaterSystem.LAYER_ABOVE_WATER
		nature.add_child(crag)

	# 2. Reused mountain bamboo groves tucked behind Yuxu Hall & East Alchemy courtyard
	var bamboo_specs := [
		[Vector3(-7.4, 1.98, -13.6), Vector3(0, 18, 0), Vector3(0.96, 1.02, 0.96)],
		[Vector3(7.6, 1.98, -13.2), Vector3(0, -34, 0), Vector3(1.00, 1.05, 1.00)],
		[Vector3(13.2, 1.22, -1.2), Vector3(0, 86, 0), Vector3(0.95, 1.00, 0.95)],
		[Vector3(12.9, 1.22, 2.1), Vector3(0, -112, 0), Vector3(0.92, 0.96, 0.92)],
		[Vector3(-7.4, 0.62, 10.2), Vector3(0, 44, 0), Vector3(0.94, 0.98, 0.94)],
		[Vector3(12.2, 0.62, 9.6), Vector3(0, -64, 0), Vector3(0.96, 1.00, 0.96)],
	]
	for i in range(bamboo_specs.size()):
		var b: Array = bamboo_specs[i]
		GlbLoader.instantiate_glb("bamboo_cluster.glb", nature, b[0], b[1], b[2], "WDBamboo_%02d" % i)

	# 3. Reused shrubs & shoreline boulders softening retaining walls
	var shrub_names := ["Shrub_01", "Shrub_02", "Shrub_03"]
	var shrub_pts := [
		[Vector3(-3.8, 0.64, 9.2), Vector3(0, 18, 0), Vector3(1.0, 0.95, 1.0)],
		[Vector3(3.8, 0.64, 9.2), Vector3(0, -40, 0), Vector3(1.0, 0.95, 1.0)],
		[Vector3(-5.2, 2.00, -7.2), Vector3(0, 70, 0), Vector3(1.05, 1.0, 1.05)],
		[Vector3(5.2, 2.00, -7.2), Vector3(0, -85, 0), Vector3(1.05, 1.0, 1.05)],
		[Vector3(7.4, 1.24, 2.9), Vector3(0, 110, 0), Vector3(0.96, 0.92, 0.96)],
		[Vector3(12.8, 1.24, 2.8), Vector3(0, -25, 0), Vector3(1.0, 0.96, 1.0)],
	]
	for i in range(shrub_pts.size()):
		var s: Array = shrub_pts[i]
		GlbLoader.instantiate_kit_part("shrub_kit.glb", shrub_names[i % shrub_names.size()], nature, s[0], s[1], s[2], "WDShrub_%02d" % i)

	var rock_names := ["ShoreRock_01", "ShoreRock_02", "ShoreRock_03", "ShoreRock_04"]
	var rock_pts := [
		[Vector3(-4.8, 0.56, 11.8), Vector3(0, 15, 0), Vector3(1.15, 0.92, 1.10)],
		[Vector3(4.9, 0.56, 11.8), Vector3(0, -35, 0), Vector3(1.12, 0.90, 1.08)],
		[Vector3(-11.4, 0.78, 2.4), Vector3(0, 88, 0), Vector3(1.22, 1.05, 1.18)],
		[Vector3(12.8, 1.12, -3.1), Vector3(0, -52, 0), Vector3(1.15, 0.95, 1.10)],
	]
	for i in range(rock_pts.size()):
		var r: Array = rock_pts[i]
		GlbLoader.instantiate_kit_part("shore_rock_kit.glb", rock_names[i % rock_names.size()], nature, r[0], r[1], r[2], "WDRock_%02d" % i)


func _build_warm_lights_and_markers() -> void:
	var fx_root := Node3D.new()
	fx_root.name = "WudangLightsAndMarkers"
	add_child(fx_root)

	# Warm amber practical lights inside Yuxu Hall porch, Alchemy cauldron firebox & Cliff Pavilion
	var light_specs := [
		[Vector3(0.0, 4.6, -9.2), Color(1.0, 0.78, 0.48), 2.4, 8.5, "YuxuPorchLight"],
		[Vector3(10.0, 2.25, 1.02), Color(1.0, 0.62, 0.28), 2.8, 6.2, "CauldronEmberLight"],
		[Vector3(-9.8, 3.3, 0.2), Color(1.0, 0.80, 0.52), 1.8, 6.5, "PavilionLanternLight"],
	]
	for ls in light_specs:
		var ol := OmniLight3D.new()
		ol.name = ls[4]
		ol.position = ls[0]
		ol.light_color = ls[1]
		ol.light_energy = ls[2]
		ol.omni_range = ls[3]
		ol.shadow_enabled = false
		fx_root.add_child(ol)
		wudang_lights.append(ol)

	# 出口路牌和各处立牌：牌面朝镜头
	SceneSign.post(fx_root, "sign_cuihu_station", RETURN_PORTAL_POS + Vector3(-2.45, 0.0, -0.35))
	SceneSign.post(fx_root, "sign_taiji", TAIJI_SIGN_POS)
	SceneSign.post(fx_root, "sign_wendao", YUXU_INTERACT_POS + Vector3(2.60, 0.0, -0.6))
	SceneSign.post(fx_root, "sign_danfang", CAULDRON_WORLD_POS + Vector3(-1.75, 0.0, 0.1))
	SceneSign.post(fx_root, "sign_jingshi", PAVILION_POS + Vector3(2.90, 0.0, -0.95))


func _build_collisions() -> void:
	collision_root = StaticBody3D.new()
	collision_root.name = "RegionS05Collisions"
	collision_root.collision_layer = CollisionBuilder.LAYER_LOWER
	collision_root.collision_mask = 0
	add_child(collision_root)

	# 1. Entrance Terrace boundary & Paifang pillars
	_add_box_col(Vector3(0.0, 1.50, 13.75), Vector3(9.0, 2.2, 0.30), 0.0, "GateBackCap")
	_add_box_col(Vector3(-4.35, 1.50, 11.00), Vector3(0.30, 2.2, 5.8), 0.0, "GateWallW")
	_add_box_col(Vector3(4.35, 1.50, 11.00), Vector3(0.30, 2.2, 5.8), 0.0, "GateWallE")
	# Gate entrance north edge flanking stair opening X in [-2.1, 2.1]
	_add_box_col(Vector3(-3.20, 1.50, 8.25), Vector3(2.2, 2.2, 0.30), 0.0, "GateNorthL")
	_add_box_col(Vector3(3.20, 1.50, 8.25), Vector3(2.2, 2.2, 0.30), 0.0, "GateNorthR")
	# Stair side walls (lower flight)
	_add_box_col(Vector3(-2.25, 1.80, 6.60), Vector3(0.30, 2.4, 3.80), 0.0, "LowerStairWallL")
	_add_box_col(Vector3(2.25, 1.80, 6.60), Vector3(0.30, 2.4, 3.80), 0.0, "LowerStairWallR")

	# 2. Taiji Plaza 4 diagonal stone balustrades (open cardinal exits!)
	var r_rail := 4.68
	for diag_idx in range(4):
		var ang := PI * 0.25 + float(diag_idx) * (PI * 0.5)
		var cx := cos(ang) * r_rail
		var cz := sin(ang) * r_rail
		var yaw_deg := -rad_to_deg(ang + PI * 0.5)
		_add_box_col(Vector3(cx, 1.95, cz), Vector3(3.75, 2.0, 0.30), yaw_deg, "TaijiRail_%d" % diag_idx)

	# 3. Grand North Stair cheek walls & Yuxu Hall forecourt parapet
	_add_box_col(Vector3(-2.35, 2.20, -5.70), Vector3(0.30, 2.4, 2.10), 0.0, "NorthStairWallL")
	_add_box_col(Vector3(2.35, 2.20, -5.70), Vector3(0.30, 2.4, 2.10), 0.0, "NorthStairWallR")
	_add_box_col(Vector3(-4.10, 2.75, -6.55), Vector3(3.6, 2.2, 0.30), 0.0, "YuxuForeWallColL")
	_add_box_col(Vector3(4.10, 2.75, -6.55), Vector3(3.6, 2.2, 0.30), 0.0, "YuxuForeWallColR")
	_add_box_col(Vector3(-5.75, 2.75, -8.50), Vector3(0.30, 2.2, 4.4), 0.0, "YuxuForeSideL")
	_add_box_col(Vector3(5.75, 2.75, -8.50), Vector3(0.30, 2.2, 4.4), 0.0, "YuxuForeSideR")

	# 4. Yuxu Hall main body wall (blocks walking into hall interior behind veranda)
	_add_box_col(Vector3(0.0, 3.60, -11.35), Vector3(8.2, 3.0, 0.60), 0.0, "YuxuHallFrontWall")
	_add_box_col(Vector3(-4.75, 3.40, -10.20), Vector3(0.30, 2.8, 3.2), 0.0, "YuxuPorchSideL")
	_add_box_col(Vector3(4.75, 3.40, -10.20), Vector3(0.30, 2.8, 3.2), 0.0, "YuxuPorchSideR")
	# Front plinth balustrade flanking grand hall stairs X in [-1.55, 1.55]
	_add_box_col(Vector3(-3.10, 2.95, -9.45), Vector3(3.0, 2.0, 0.25), 0.0, "YuxuPlinthRailL")
	_add_box_col(Vector3(3.10, 2.95, -9.45), Vector3(3.0, 2.0, 0.25), 0.0, "YuxuPlinthRailR")

	# 5. East Walkway & Alchemy Courtyard perimeter + Bronze Cauldron collider
	_add_box_col(Vector3(5.8, 2.0, -1.70), Vector3(2.8, 2.0, 0.25), 0.0, "EastWalkWallN")
	_add_box_col(Vector3(5.8, 2.0, 1.70), Vector3(2.8, 2.0, 0.25), 0.0, "EastWalkWallS")
	_add_box_col(Vector3(10.0, 2.2, -2.95), Vector3(7.4, 2.6, 0.40), 0.0, "AlchemyRearWall")
	_add_box_col(Vector3(13.65, 2.2, 0.2), Vector3(0.30, 2.6, 7.2), 0.0, "AlchemyEastWall")
	_add_box_col(Vector3(10.0, 2.0, 3.70), Vector3(7.4, 2.2, 0.30), 0.0, "AlchemySouthEdge")
	_add_box_col(Vector3(6.35, 2.0, -2.35), Vector3(0.30, 2.2, 1.50), 0.0, "AlchemyWestEdgeN")
	_add_box_col(Vector3(6.35, 2.0, 2.65), Vector3(0.30, 2.2, 2.10), 0.0, "AlchemyWestEdgeS")
	# Alchemy Cauldron solid cylinder collider (radius 0.88m at (10.0, 1.60, 1.02))
	_add_cyl_col(CAULDRON_WORLD_POS + Vector3(0.0, 0.90, 0.0), 0.90, 1.90, "AlchemyCauldronCol")

	# 6. West Cliff Causeway & Cliff Pavilion safety railings (zero cliff falloff!)
	_add_box_col(Vector3(-6.1, 2.0, -1.35), Vector3(3.4, 2.0, 0.25), 0.0, "WestCauseWallN")
	_add_box_col(Vector3(-6.1, 2.0, 1.75), Vector3(3.4, 2.0, 0.25), 0.0, "WestCauseWallS")
	_add_box_col(Vector3(-12.20, 2.30, 0.20), Vector3(0.30, 2.4, 4.9), 0.0, "PavilionEdgeWest")
	_add_box_col(Vector3(-9.80, 2.30, -2.20), Vector3(4.9, 2.4, 0.30), 0.0, "PavilionEdgeNorth")
	_add_box_col(Vector3(-9.80, 2.30, 2.60), Vector3(4.9, 2.4, 0.30), 0.0, "PavilionEdgeSouth")
	# Small central stone tea/incense table collider inside Cliff Pavilion
	_add_cyl_col(PAVILION_POS + Vector3(0.0, 0.80, 0.0), 0.56, 1.40, "PavilionTableCol")


func _add_box_col(center: Vector3, size: Vector3, rot_deg_y: float, col_name: String) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
	cs.rotation_degrees = Vector3(0.0, rot_deg_y, 0.0)
	collision_root.add_child(cs)
	return cs


func _add_cyl_col(center: Vector3, radius: float, height: float, col_name: String) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	cs.shape = cyl
	cs.position = center
	collision_root.add_child(cs)
	return cs


# ================================================================ 镜头遮挡让位（走 OccluderFader 淡出 / 淡入，影子保留）
func _ready() -> void:
	_occluder_fader = OccluderFader.new()
	_occluder_fader.name = "OccluderFader"
	add_child(_occluder_fader)
	visibility_changed.connect(_occluder_fader.sync_shadow_visibility)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	# 进战斗时本区域隐藏，当前是战斗镜头，不能拿来判定遮挡；状态原样留到回来
	if cam == null or player == null or not is_visible_in_tree():
		return
	sync_camera_occlusion(cam.global_position, player.position, false)
	_occluder_fader.advance(delta)


## 挡在镜头和侠客之间的建筑让位，返回正在让位的 id
func sync_camera_occlusion(cam_pos: Vector3, hero_pos: Vector3, immediate: bool = true) -> Array[String]:
	if _occlusion_entries.is_empty():
		for pattern: String in OCCLUDERS_WIDE + OCCLUDERS_BODY:
			for n in find_children(pattern, "Node3D", true, false):
				var entry := OccluderFader.build_entry(n.name, n as Node3D)
				if entry.is_empty():
					continue
				entry["samples"] = SAMPLES_WIDE if pattern in OCCLUDERS_WIDE else SAMPLES_BODY
				_occluder_fader.register(n.name, n as Node3D)
				_occlusion_entries.append(entry)
	var blocked: Dictionary = {}
	for entry: Dictionary in _occlusion_entries:
		for off: Vector3 in entry["samples"]:
			var dvec := hero_pos + off - cam_pos
			var dist := dvec.length()
			if dist > 0.05 and OccluderFader.ray_hits_entry(cam_pos, dvec / dist, dist, entry):
				blocked[entry["id"]] = true
				break
	_occluder_fader.set_blocked(blocked, immediate)
	var out: Array[String] = []
	out.assign(blocked.keys())
	return out


func get_occluder_fader() -> OccluderFader:
	return _occluder_fader
