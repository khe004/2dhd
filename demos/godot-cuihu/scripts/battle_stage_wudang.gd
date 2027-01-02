class_name BattleStageWudang
extends BattleStage

## 武当擂台棋盘（任务 #30）：玉虚宫前的白石擂台，真武大典的三场擂台在这里开打。
## - 地面正中的太极纹直接用太极广场 wd_taiji_plaza.glb 的拼花件，和探索时看到的是同一块
## - 北面玉虚宫、道旗、香客与观礼弟子；东西两侧是悬崖古松；四周云海（不用翠湖水面）
## - 网格、镜头、景深沿用 BattleStage

const HALL_POS := Vector3(0.0, 0.72, -10.60) # 12x7 布局坐标，搭好后随布景外推
const MEDALLION_LOCAL_Y := 0.25 # 拼花件在 GLB 里的高度
const MEDALLION_TINT := Color(0.66, 0.70, 0.72)
const CLOUD_DAY := Color(0.84, 0.88, 0.87)
const CLOUD_DUSK := Color(0.30, 0.38, 0.54)
const CLOUD_FLOOR_DAY := Color(0.40, 0.51, 0.53)
const CLOUD_FLOOR_DUSK := Color(0.10, 0.14, 0.23)
## 台外草坡与崖壁的底色。冬天积雪只落在朝上的面，竖直的坡壁会显得又绿又暗，所以冬天换一档带霜的亮色（任务 #32）
const GRASS_TINT := Color(0.76, 0.84, 0.78)
const GRASS_TINT_WINTER := Color(1.90, 2.00, 2.10)
const CLIFF_TINT := Color(0.58, 0.64, 0.66)
const CLIFF_TINT_WINTER := Color(1.15, 1.25, 1.32)

var cloud_mats: Array[ShaderMaterial] = []
var cloud_floor_mat: StandardMaterial3D
var spectator_mats: Array[ShaderMaterial] = []
var _spectators: Array[Array] = [] # [图，站的高度]
var side_grass_mat: ShaderMaterial
var side_cliff_mat: ShaderMaterial
var _spectator_rows: Array[int] = []


func get_stage_id() -> String:
	return "wudang_arena"


func uses_shared_water() -> bool:
	return false


func get_shelter_box() -> AABB:
	return AABB(fit_point(HALL_POS) + Vector3(-3.90, 0.0, -2.40), Vector3(7.80, 4.20, 5.20))


func _build_scenery() -> void:
	var mat_deck := _make_world_season_mat("stone_block", 3, TextureLoader.pixel_uv_scale_for("stone_block"), Color(0.66, 0.70, 0.71), 0.90, 0.60)
	var mat_white := _make_world_season_mat("plaster", 3, TextureLoader.pixel_uv_scale_for("plaster"), Color(0.80, 0.83, 0.82), 0.84, 0.60)
	var mat_plaza := _make_world_season_mat("cobble", 3, TextureLoader.pixel_uv_scale_for("cobble"), Color(0.70, 0.74, 0.73), 0.90, 0.60)
	var mat_grass := _make_world_season_mat("grass", 1, TextureLoader.pixel_uv_scale_for("grass"), GRASS_TINT, 0.92, 0.80)
	var mat_cliff := _make_world_season_mat("cliff", 7, TextureLoader.pixel_uv_scale_for("cliff"), CLIFF_TINT, 0.94, 0.80)
	battle_world_mats = [mat_white, mat_plaza, mat_grass, mat_cliff]
	side_grass_mat = mat_grass
	side_cliff_mat = mat_cliff
	swept_mats = [mat_deck] # 大典期间有弟子扫雪

	_build_arena(mat_deck, mat_white, mat_plaza, mat_grass, mat_cliff)
	_build_landmarks()
	_build_peaks_and_pines()
	_build_cloud_sea()
	_build_spectators()


func _build_arena(mat_deck: Material, mat_white: Material, mat_plaza: Material, mat_grass: Material, mat_cliff: Material) -> void:
	var root := Node3D.new()
	root.name = "WudangArena"
	add_child(root)
	const L := WaterSystem.LAYER_ABOVE_WATER

	# 1. 擂台石面（顶面 Y=0.72，与 GRID_Y 一致）+ 山体基座
	_add_box(root, Vector3(0.0, 0.44, 0.20), Vector3(14.20, 0.56, 8.50), mat_deck, L, Vector3.ZERO, "ArenaDeck")
	_add_box(root, Vector3(0.0, 0.08, 0.20), Vector3(14.60, 0.18, 8.90), mat_white, L, Vector3.ZERO, "ArenaPlinthTrim")
	_add_box(root, Vector3(0.0, -4.50, 0.20), Vector3(15.40, 9.00, 9.60), mat_cliff, L, Vector3.ZERO, "ArenaCliffPillar")

	# 2. 太极拼花：半径 3.85 m，铺在盘面正中 7 行；比石面高 4 mm，低于格子层 0.735
	var medallion := GlbLoader.instantiate_kit_part("wd_taiji_plaza.glb", "Taiji_Medallion", root, Vector3(0.0, GRID_Y + 0.004 - MEDALLION_LOCAL_Y, GRID_CENTER_Z), Vector3.ZERO, Vector3.ONE, "ArenaTaijiMedallion")
	if medallion != null:
		_tone_down_medallion(medallion as MeshInstance3D)

	# 3. 望柱石栏：北侧留出正中登台口，东西两侧整排，南侧只留矮缘，不挡镜头
	for side in [-1.0, 1.0]:
		_add_balustrade(root, Vector3(side * 2.10, GRID_Y, -3.95), Vector3(side * 6.95, GRID_Y, -3.95), 3, mat_deck, mat_white)
		_add_balustrade(root, Vector3(side * 6.95, GRID_Y, -3.95), Vector3(side * 6.95, GRID_Y, 1.90), 4, mat_deck, mat_white)
	_add_box(root, Vector3(0.0, 0.745, 4.32), Vector3(14.20, 0.08, 0.24), mat_white, L, Vector3.ZERO, "CurbSouth")

	# 4. 南面下山石阶（拉远时可见）
	for i in range(7):
		_add_box(root, Vector3(0.0, 0.44 - 0.22 * float(i), 4.72 + 0.44 * float(i)), Vector3(4.40, 0.24, 0.48), mat_deck, L, Vector3.ZERO, "SouthStep_%d" % i)
	_add_box(root, Vector3(0.0, -5.20, 6.30), Vector3(5.40, 7.60, 4.20), mat_cliff, L, Vector3.ZERO, "SouthStepCliff")

	# 5. 玉虚宫前庭与两侧草坡
	_add_box(root, Vector3(0.0, 0.40, -9.30), Vector3(14.60, 0.64, 10.50), mat_plaza, L, Vector3.ZERO, "HallForecourt")
	for side in [-1.0, 1.0]:
		_add_box(root, Vector3(side * 11.80, 0.36, -9.60), Vector3(9.00, 0.62, 9.90), mat_grass, L, Vector3.ZERO, "ForecourtGrass")
	_add_box(root, Vector3(0.0, -4.60, -9.80), Vector3(33.0, 9.30, 10.40), mat_cliff, L, Vector3.ZERO, "ForecourtCliff")



## 拼花原本黑白对比很强，会盖过蓝 / 金 / 红格子；复制一份材质压暗，不影响探索时的太极广场
func _tone_down_medallion(mi: MeshInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(mi.mesh.get_surface_count()):
		var src := mi.get_active_material(i) as ShaderMaterial
		if src == null:
			continue
		var m := src.duplicate() as ShaderMaterial
		m.set_shader_parameter("albedo_color", MEDALLION_TINT)
		mi.set_surface_override_material(i, m)
		swept_mats.append(m)


## 从 a 到 b 的一段石栏：等距望柱 + 栏板 + 扶手
func _add_balustrade(parent: Node3D, a: Vector3, b: Vector3, spans: int, mat_panel: Material, mat_post: Material) -> void:
	const L := WaterSystem.LAYER_ABOVE_WATER
	var along_x := absf(b.x - a.x) > absf(b.z - a.z)
	var seg := (b - a) / float(spans)
	for i in range(spans + 1):
		var p := a + seg * float(i)
		_add_box(parent, p + Vector3(0.0, 0.34, 0.0), Vector3(0.20, 0.68, 0.20), mat_post, L, Vector3.ZERO, "RailPost")
		_add_box(parent, p + Vector3(0.0, 0.73, 0.0), Vector3(0.13, 0.12, 0.13), mat_post, L, Vector3.ZERO, "RailPostCap")
	var full := (b - a).length()
	var mid := (a + b) * 0.5
	var sz_panel := Vector3(full, 0.30, 0.09) if along_x else Vector3(0.09, 0.30, full)
	var sz_rail := Vector3(full, 0.09, 0.15) if along_x else Vector3(0.15, 0.09, full)
	_add_box(parent, mid + Vector3(0.0, 0.17, 0.0), sz_panel, mat_panel, L, Vector3.ZERO, "RailPanel")
	_add_box(parent, mid + Vector3(0.0, 0.49, 0.0), sz_rail, mat_post, L, Vector3.ZERO, "RailTop")


func _build_landmarks() -> void:
	var root := Node3D.new()
	root.name = "WudangLandmarks"
	add_child(root)
	GlbLoader.instantiate_glb("wd_yuxu_hall.glb", root, HALL_POS, Vector3.ZERO, Vector3.ONE, "ArenaYuxuHall")
	GlbLoader.instantiate_glb("wd_cliff_pavilion.glb", root, Vector3(-12.60, 0.66, -7.60), Vector3(0.0, 24.0, 0.0), Vector3.ONE, "ArenaCliffPavilion")

	var banners := [
		[Vector3(-6.55, 0.72, -4.75), 14.0], [Vector3(5.85, 0.72, -4.75), -14.0],
		[Vector3(-2.75, 0.72, -5.05), 6.0], [Vector3(2.35, 0.72, -5.05), -6.0],
	]
	for i in range(banners.size()):
		GlbLoader.instantiate_kit_part("wd_pine_steps.glb", "WD_TaoBanner", root, banners[i][0], Vector3(0.0, banners[i][1], 0.0), Vector3.ONE, "ArenaBanner_%d" % i)

	# 台角石灯：暮色和雨雪天随 AtmosphereSystem 变亮
	var mat_stone := battle_world_mats[0]
	for cfg in [[Vector3(-7.45, 0.72, -4.45), "ArenaLanternNW"], [Vector3(7.45, 0.72, -4.45), "ArenaLanternNE"], [Vector3(-6.92, 0.76, 4.20), "ArenaLanternSW"], [Vector3(6.92, 0.76, 4.20), "ArenaLanternSE"]]:
		_add_stone_lantern(root, cfg[0], cfg[1], mat_stone)

	interior_light = OmniLight3D.new()
	interior_light.name = "YuxuPorchLight"
	interior_light.position = HALL_POS + Vector3(0.0, 2.60, 2.90)
	interior_light.light_color = Color(1.0, 0.78, 0.48)
	interior_light.light_energy = 2.2
	interior_light.omni_range = 7.5
	interior_light.omni_attenuation = 1.2
	root.add_child(interior_light)


func _add_stone_lantern(parent: Node3D, pos: Vector3, node_name: String, mat_stone: Material) -> void:
	const L := WaterSystem.LAYER_ABOVE_WATER
	var ln := Node3D.new()
	ln.name = node_name
	ln.position = pos
	parent.add_child(ln)
	_add_box(ln, Vector3(0.0, 0.06, 0.0), Vector3(0.36, 0.12, 0.36), mat_stone, L, Vector3.ZERO, "Base")
	_add_box(ln, Vector3(0.0, 0.31, 0.0), Vector3(0.14, 0.38, 0.14), mat_stone, L, Vector3.ZERO, "Post")
	_add_box(ln, Vector3(0.0, 0.53, 0.0), Vector3(0.32, 0.07, 0.32), mat_stone, L, Vector3.ZERO, "Tray")
	_add_box(ln, Vector3(0.0, 0.84, 0.0), Vector3(0.40, 0.08, 0.40), mat_stone, L, Vector3.ZERO, "Roof")
	_add_box(ln, Vector3(0.0, 0.92, 0.0), Vector3(0.16, 0.10, 0.16), mat_stone, L, Vector3.ZERO, "Finial")
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.96, 0.78, 0.50)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.66, 0.30)
	glow.emission_energy_multiplier = 1.5
	_add_box(ln, Vector3(0.0, 0.68, 0.0), Vector3(0.22, 0.24, 0.22), glow, L, Vector3.ZERO, "Flame", false)
	for cx in [-0.12, 0.12]:
		for cz in [-0.12, 0.12]:
			_add_box(ln, Vector3(cx, 0.68, cz), Vector3(0.05, 0.24, 0.05), mat_stone, L, Vector3.ZERO, "Pillar", false)
	_add_warm_light(ln, Vector3(0.0, 0.70, 0.0), 7.4, node_name + "Light")


func _add_warm_light(parent: Node3D, pos: Vector3, rng: float, node_name: String) -> void:
	var lgt := OmniLight3D.new()
	lgt.name = node_name
	lgt.light_color = Color(1.0, 0.68, 0.34)
	lgt.light_energy = 2.2
	lgt.omni_range = rng
	lgt.omni_attenuation = 1.25
	lgt.position = pos
	parent.add_child(lgt)
	lantern_lights.append(lgt)


func _build_peaks_and_pines() -> void:
	var root := Node3D.new()
	root.name = "WudangPeaks"
	add_child(root)
	var peaks := [
		["Cliff_Left", Vector3(-13.5, -1.0, -17.0), 12.0, 1.55], ["Cliff_Right", Vector3(-5.5, 0.2, -19.0), -6.0, 1.70],
		["Cliff_Left", Vector3(5.5, 0.2, -19.0), 8.0, 1.70], ["Cliff_Right", Vector3(13.8, -1.0, -17.0), -14.0, 1.55],
		["Cliff_Right", Vector3(-21.0, -7.5, -9.0), 34.0, 1.60], ["Cliff_Left", Vector3(21.5, -7.5, -8.5), -34.0, 1.60],
		["Cliff_Gorge", Vector3(-23.0, -9.5, 2.0), 62.0, 1.40], ["Cliff_Gorge", Vector3(23.5, -9.5, 2.5), -62.0, 1.40],
	]
	# 前庭崖壁外贴的山石，打破平直的石壁；顶都在草坡以下
	for side in [-1.0, 1.0]:
		peaks.append(["Cliff_Left", Vector3(side * 9.90, -6.70, -5.40), side * 8.0, 0.80])
		peaks.append(["Cliff_Right", Vector3(side * 14.80, -8.00, -5.80), side * -10.0, 0.86])
	for i in range(peaks.size()):
		var c: Array = peaks[i]
		GlbLoader.instantiate_kit_part("cliff_kit.glb", c[0], root, c[1], Vector3(0.0, c[2], 0.0), Vector3.ONE * float(c[3]), "ArenaPeak_%d" % i)

	var pines := [
		[Vector3(-10.40, 0.66, -5.60), 24.0, 1.08], [Vector3(10.30, 0.66, -5.60), 205.0, 1.10],
		[Vector3(-7.10, 0.66, -9.60), 70.0, 1.15], [Vector3(7.30, 0.66, -9.40), -40.0, 1.18],
		[Vector3(12.60, 0.66, -7.60), -100.0, 1.12],
	]
	for i in range(pines.size()):
		var p: Array = pines[i]
		GlbLoader.instantiate_kit_part("wd_pine_steps.glb", "WD_AncientPine", root, p[0], Vector3(0.0, p[1], 0.0), Vector3.ONE * float(p[2]), "ArenaPine_%d" % i)

	var shrubs := [
		[Vector3(-8.60, 0.66, -5.30), 20.0], [Vector3(8.70, 0.66, -5.35), 85.0],
		[Vector3(-7.90, 0.66, -6.60), -35.0], [Vector3(8.00, 0.66, -6.70), 140.0],
	]
	for i in range(shrubs.size()):
		GlbLoader.instantiate_kit_part("shrub_kit.glb", "Shrub_0%d" % (i % 3 + 1), root, shrubs[i][0], Vector3(0.0, shrubs[i][1], 0.0), Vector3.ONE * 1.1, "ArenaShrub_%d" % i)


func _build_cloud_sea() -> void:
	var root := Node3D.new()
	root.name = "WudangCloudSea"
	add_child(root)
	# 云海底：不受光的一整片，山体阴影不会落上去；上面再叠流动的云层
	cloud_floor_mat = StandardMaterial3D.new()
	cloud_floor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud_floor_mat.albedo_color = CLOUD_FLOOR_DAY
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "ArenaCloudFloor"
	var fq := QuadMesh.new()
	fq.size = Vector2(220.0, 200.0)
	floor_mi.mesh = fq
	floor_mi.material_override = cloud_floor_mat
	floor_mi.position = Vector3(0.0, -5.20, -20.0)
	floor_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	floor_mi.layers = WaterSystem.LAYER_MAIN_ONLY
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(floor_mi)

	var shader := load("res://shaders/water_mist.gdshader") as Shader
	# [中心, 尺寸, 密度, 流向, 相位]；层层叠起来才像云海，全部压在擂台面以下
	var patches := [
		[Vector3(-15.0, -0.70, 0.5), Vector2(26.0, 20.0), 1.60, Vector2(0.10, 0.05), 0.5],
		[Vector3(15.0, -0.75, 0.0), Vector2(26.0, 20.0), 1.60, Vector2(-0.09, 0.06), 1.9],
		[Vector3(-16.0, -1.80, 4.0), Vector2(34.0, 26.0), 1.90, Vector2(0.07, -0.04), 3.3],
		[Vector3(16.0, -1.90, 4.0), Vector2(34.0, 26.0), 1.90, Vector2(-0.06, -0.05), 4.7],
		[Vector3(0.0, -2.60, 11.0), Vector2(46.0, 18.0), 1.90, Vector2(0.08, 0.02), 5.8],
		[Vector3(0.0, -3.60, 4.0), Vector2(80.0, 60.0), 2.20, Vector2(0.05, 0.03), 2.4],
		[Vector3(0.0, -5.00, 0.0), Vector2(110.0, 80.0), 2.40, Vector2(-0.04, 0.03), 7.1],
		[Vector3(-13.0, -4.40, -1.0), Vector2(30.0, 16.0), 2.60, Vector2(0.04, 0.02), 8.3],
		[Vector3(13.0, -4.30, -1.0), Vector2(30.0, 16.0), 2.60, Vector2(-0.04, 0.02), 9.6],
	]
	# 立着的两片贴在前庭崖脚，遮住石壁和云海相接的硬边
	for side in [-1.0, 1.0]:
		patches.append([Vector3(side * 13.0, -4.40, -3.40), Vector2(26.0, 4.60), 2.60, Vector2(0.05 * side, 0.0), 11.0 + side, true])
	for i in range(patches.size()):
		var c: Array = patches[i]
		var m := ShaderMaterial.new()
		m.shader = shader
		m.render_priority = 1
		m.set_shader_parameter("mist_color", CLOUD_DAY)
		m.set_shader_parameter("mist_opacity", 0.62)
		# 云团大小按世界尺度走：约 5 米一团，不随面片变大而糊成一片
		m.set_shader_parameter("noise_scale", (c[1] as Vector2).x / 5.0)
		m.set_shader_parameter("density_scale", c[2])
		m.set_shader_parameter("flow_dir", c[3])
		m.set_shader_parameter("phase_seed", c[4])
		cloud_mats.append(m)
		var mi := MeshInstance3D.new()
		mi.name = "ArenaCloud_%d" % i
		var q := QuadMesh.new()
		q.size = c[1]
		mi.mesh = q
		mi.material_override = m
		mi.position = c[0]
		mi.rotation_degrees = Vector3(0.0 if c.size() > 5 else -90.0, 0.0, 0.0)
		mi.layers = WaterSystem.LAYER_MAIN_ONLY
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


## 观礼的武当众人：只是布景，全部站在棋盘外；默认机位下头顶要低于行动顺序条（精灵行序：0 正面 / 1 向左 / 2 向右）
func _build_spectators() -> void:
	var root := Node3D.new()
	root.name = "WudangSpectators"
	add_child(root)
	var cast := [
		["npc_wudang_qingxu", Vector3(-0.95, 0.72, -4.55), 0],
		["npc_wudang_song", Vector3(0.95, 0.72, -4.55), 0],
		["npc_wudang_disciple", Vector3(-4.95, 0.72, -4.95), 0],
		["npc_wudang_disciple", Vector3(-3.85, 0.72, -4.70), 0],
		["npc_wudang_songhe", Vector3(3.95, 0.72, -4.95), 0],
		["npc_wudang_disciple", Vector3(5.05, 0.72, -5.20), 0],
	]
	var shader := load("res://shaders/pixel_sprite_normal.gdshader") as Shader
	for i in range(cast.size()):
		var c: Array = cast[i]
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("albedo_tex", TextureLoader.load_tex(str(c[0]) + "_sheet.png"))
		mat.set_shader_parameter("normal_tex", TextureLoader.load_tex(str(c[0]) + "_normal.png"))
		mat.set_shader_parameter("grid_size", Vector2(4.0, 4.0))
		mat.set_shader_parameter("frame_coords", Vector2(0.0, float(c[2])))
		SpriteBreath.enable(mat)
		mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
		mat.set_shader_parameter("normal_depth", 1.05)
		mat.set_shader_parameter("roughness_val", 0.85)
		mat.set_shader_parameter("specular_val", 0.12)
		var mi := MeshInstance3D.new()
		mi.name = "Spectator_%d" % i
		var q := QuadMesh.new()
		q.size = Vector2(64.0, 96.0) * PlayerController.PIXEL_SIZE
		mi.mesh = q
		mi.material_override = mat
		mi.position = (c[1] as Vector3) + Vector3(0.0, PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE, 0.0)
		mi.layers = WaterSystem.LAYER_ABOVE_WATER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		root.add_child(mi)
		_spectators.append([mi, (c[1] as Vector3).y])
		spectator_mats.append(mat)
		_spectator_rows.append(int(c[2]))


## 半夜打的仗没人在边上看
func show_crowd(on: bool) -> void:
	for s: Array in _spectators:
		(s[0] as Node3D).visible = on


func stretch_figures() -> void:
	for s: Array in _spectators:
		var mi: MeshInstance3D = s[0]
		var stretch := figure_stretch(Vector3(mi.position.x, float(s[1]), mi.position.z))
		mi.scale.y = stretch
		mi.position.y = float(s[1]) + PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE * stretch


## BattleManager 每帧调用；云海是无光照材质，要自己跟着昼夜变色
func sync_dusk_fill(is_dusk: bool, is_winter: bool) -> void:
	super.sync_dusk_fill(is_dusk, is_winter)
	side_grass_mat.set_shader_parameter("albedo_color", GRASS_TINT_WINTER if is_winter else GRASS_TINT)
	side_cliff_mat.set_shader_parameter("albedo_color", CLIFF_TINT_WINTER if is_winter else CLIFF_TINT)
	cloud_floor_mat.albedo_color = CLOUD_FLOOR_DUSK if is_dusk else CLOUD_FLOOR_DAY
	for m in cloud_mats:
		m.set_shader_parameter("mist_color", CLOUD_DUSK if is_dusk else CLOUD_DAY)
