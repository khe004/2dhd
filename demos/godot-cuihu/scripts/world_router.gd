class_name WorldRouter
extends Node3D

## 通用跨区路由器（对齐 docs/WORLD_MAP.md v3 Schema 与 docs/SYSTEMS_PLAN.md 第 5 节）：
## - 负责 T01 ↔ T02 切图与 0.40s 墨幕淡入淡出转场、出生点与朝向定位
## - T01 西村口外的官道上挂接通用 PortalArea3D
## - 在 T02 挂接东返回门、西洛阳路牌与解耦的 encounter_triggered(encounter_id, meta) 遭遇接口

signal region_changing(from_region: String, to_region: String)
signal region_changed(region_id: String, spawn_id: String)
## 墨幕切图完全结束、玩家重新能动之后发出（立即切图时紧跟 region_changed 发出）
signal transition_finished(region_id: String)
signal encounter_triggered(encounter_id: String, encounter_meta: Dictionary)
signal portal_blocked(portal_id: String, message: String)
## 区域里的地标交互点被触发（洛阳的武馆 / 书院 / 布告栏 / 客栈），后续拜师、悬赏等玩法接这里
signal region_point_triggered(region_id: String, point_id: String)
signal wuguan_spar_requested()
signal interior_toast_requested(msg: String)

const REGIONS_DATA_PATH := "res://data/world_regions.json"
## 已经能进的区域；其余区域（少林等）在 world_regions.json 里先占位
const PLAYABLE_REGIONS := [
	"T01_watertown_proto",
	"T02_heifeng_road_proto",
	"C01_luoyang_city",
	"C01_ly_south_gate",
	"W00_world_map",
	"C01_ly_wuguan_yard",
	"C01_ly_inn_hall",
	"C01_ly_shuyuan_hall",
	"S05_wudang_alchemy",
	"S05_wudang_hall",
	"S05_wudang_dorm",
	"S05_wudang_mountain",
	"S05_wudang_wild",
]
## 并进别的图里的旧区域：旧 id -> [新 id, 坐标平移]。旧存档按这个换算，出生点名字没变
const MERGED_REGIONS := {
	"S05_wudang_gate": ["S05_wudang_mountain", RegionWudangGate.AT],
	"S05_wudang_back": ["S05_wudang_mountain", RegionWudangBack.AT],
}
## 洛阳 2026-12 整张重做过，坐标全变了。存档里记着布局版本，旧的按原来在哪条街挪到新图对应的街口
const LUOYANG_LAYOUT := 4 # 2 是全城合成一张图，3 是北街西半段前后错落，4 是全城错落
const LUOYANG_MOVED := { # 和 world_regions.json 里同名的出生点一致
	"west_entry": [-33.0, 0.0, -2.9],
	"east_entry": [31.0, 0.0, -2.9],
	"north_entry": [0.0, 4.0, -24.5],
	"plaza": [0.0, -0.45, 4.4],
}
## 武当室内：都继承 InteriorRoom，搭法相同
const WUDANG_ROOMS := {
	"S05_wudang_alchemy": "res://scripts/region_wudang_alchemy.gd",
	"S05_wudang_hall": "res://scripts/region_wudang_hall.gd",
	"S05_wudang_dorm": "res://scripts/region_wudang_dorm.gd",
}
## 有水但不用翠湖那片水面的图：水线以下不积雪
const WATERLINES := {"C01_luoyang_city": RegionLuoyangEastMarket.WATER_Y + 0.1, "C01_ly_south_gate": RegionLuoyangSouthGate.WATER_Y + 0.1, "W00_world_map": RegionWorldMap.WATER_Y + 0.1}
const OWN_LEAVES := ["C01_luoyang_city", "C01_ly_south_gate"] # 自己带秋叶的图
const LUOYANG_INTERIOR_REGIONS := [
	"C01_ly_wuguan_yard",
	"C01_ly_inn_hall",
	"C01_ly_shuyuan_hall",
]
## 翠湖共用的水面、池底、远山：T02 的河道要用，洛阳城地面和水面同高（y = 0），进城时要藏起来
const SHARED_WATER_NODES := ["CuihuWater", "PondBed", "DistantInkMountains"]
const CURTAIN_HALF_DURATION := 0.18
const CURTAIN_HOLD_DURATION := 0.04

var regions_by_id: Dictionary = {}
var region_list: Array[Dictionary] = []
var sect_summaries: Array[Dictionary] = []
var schema_version: int = 0

## 剧情拦路：Callable(portal) -> String，返回非空就不放行并把这句话提示给玩家
var portal_guard: Callable
var current_region_id: String = "T01_watertown_proto"
var current_spawn_id: String = "default"
var visited_regions: Dictionary = {}
var cleared_encounters: Dictionary = {}

# External system references wired by main.gd
var main_root: Node3D
var player: PlayerController
var atmosphere_system: AtmosphereSystem
var hud: CuihuHUD
var on_snap_camera: Callable = Callable()

# Active dynamic region & portal/encounter trigger nodes
var active_region_node: Node3D = null
## 当前动态区域（RegionHeifengRoad / RegionLuoyangCity / RegionWudangMountain），按方法名调用，不绑死某个区域类型
var active_region_script_ref: Variant = null
var t01_portal_root: Node3D = null
var t01_wudang_portal_root: Node3D = null
var sects_marked: Callable = Callable() # 问过清风使没有
var dynamic_trigger_root: Node3D = null
var active_portals: Array[Dictionary] = []
var active_encounters: Array[Dictionary] = []
var encounters_off := false # 夜里演支线、跟着人走：野兽收起来，路上的人、差事点和自动开演的戏都不理，只留出口
var daily_usage: Callable # main.gd 接 GameState.get_daily_usage_count

# Saved T01 StaticBody3D collision layers so T01 never blocks Player while exploring T02
var _t01_saved_col_layers: Dictionary = {}

# Own 0.40s ink-curtain transition layer
var _curtain_layer: CanvasLayer
var _curtain_top: ColorRect
var _curtain_bottom: ColorRect
var _curtain_vignette: ColorRect
var _transition_busy: bool = false
var _night_forced: bool = false # 天是因为夜里的差事才黑的


func setup(p_main: Node3D, p_player: PlayerController, p_atmo: AtmosphereSystem, p_hud: CuihuHUD, p_snap_cam: Callable) -> void:
	main_root = p_main
	player = p_player
	atmosphere_system = p_atmo
	hud = p_hud
	on_snap_camera = p_snap_cam

	_load_regions_data()
	_build_ink_curtain()
	_build_t01_west_portal_visual_and_area()
	_build_t01_wudang_portal_visual_and_area()

	visited_regions[current_region_id] = true
	_show_village(true)
	_rebuild_active_region_triggers(current_region_id)
	_sync_region_hud_header(current_region_id)


func _load_regions_data() -> void:
	regions_by_id.clear()
	region_list.clear()
	sect_summaries.clear()

	if not FileAccess.file_exists(REGIONS_DATA_PATH):
		push_error("WorldRouter: missing " + REGIONS_DATA_PATH)
		return
	var raw := FileAccess.get_file_as_string(REGIONS_DATA_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_error("WorldRouter: failed to parse " + REGIONS_DATA_PATH)
		return
	var data: Dictionary = parsed
	schema_version = int(data.get("schema_version", 0))
	var regs: Array = data.get("regions", [])
	for item in regs:
		if item is Dictionary:
			var r: Dictionary = item
			var rid := str(r.get("region_id", ""))
			if rid != "":
				regions_by_id[rid] = r
				region_list.append(r)
	var sects: Array = data.get("sect_summaries", [])
	for s in sects:
		if s is Dictionary:
			sect_summaries.append(s)


func validate_data() -> Array[String]:
	var errs: Array[String] = []
	if schema_version != 3:
		errs.append("world_regions.json schema_version expected 3, got %d" % schema_version)
	for req_id in ["W00_world_map", "T01_watertown_proto", "T02_heifeng_road_proto", "C01_luoyang_city", "C01_ly_south_gate", "S05_wudang_mountain", "S05_wudang_wild", "S05_wudang_alchemy", "S05_wudang_hall", "S05_wudang_dorm"]:
		if not regions_by_id.has(req_id):
			errs.append("world_regions.json missing required region: " + req_id)
	for rid in regions_by_id.keys():
		var r: Dictionary = regions_by_id[rid]
		for req_field in ["display_name", "province", "region_type", "default_atmosphere", "audio_profile", "uses_shared_water"]:
			if not r.has(req_field):
				errs.append("region %s missing field %s" % [rid, req_field])
		var portals: Array = r.get("portals", [])
		for p in portals:
			if p is Dictionary:
				var pd: Dictionary = p
				var target_r := str(pd.get("target_region", ""))
				var target_s := str(pd.get("target_spawn", ""))
				if bool(pd.get("enabled", true)) and target_r != "":
					if not regions_by_id.has(target_r):
						errs.append("portal %s in %s targets unknown region %s" % [str(pd.get("portal_id", "")), rid, target_r])
					else:
						var tr_spawns: Dictionary = (regions_by_id[target_r] as Dictionary).get("spawns", {})
						if target_s != "" and not tr_spawns.has(target_s):
							errs.append("portal %s targets unknown spawn %s in %s" % [str(pd.get("portal_id", "")), target_s, target_r])
	if sect_summaries.size() < 2:
		errs.append("world_regions.json sect_summaries expected >=2 entries")
	return errs


func _build_ink_curtain() -> void:
	_curtain_layer = CanvasLayer.new()
	_curtain_layer.name = "WorldRouterInkCurtain"
	_curtain_layer.layer = 95
	add_child(_curtain_layer)

	_curtain_vignette = ColorRect.new()
	_curtain_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain_vignette.color = Color(0.03, 0.04, 0.05, 0.0)
	_curtain_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain_vignette.visible = false
	_curtain_layer.add_child(_curtain_vignette)

	_curtain_top = ColorRect.new()
	_curtain_top.anchor_left = 0.0
	_curtain_top.anchor_right = 1.0
	_curtain_top.anchor_top = 0.0
	_curtain_top.anchor_bottom = 0.0
	_curtain_top.offset_bottom = 0.0
	_curtain_top.color = Color(0.04, 0.05, 0.06, 0.98)
	_curtain_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain_top.visible = false
	_curtain_layer.add_child(_curtain_top)

	_curtain_bottom = ColorRect.new()
	_curtain_bottom.anchor_left = 0.0
	_curtain_bottom.anchor_right = 1.0
	_curtain_bottom.anchor_top = 1.0
	_curtain_bottom.anchor_bottom = 1.0
	_curtain_bottom.offset_top = 0.0
	_curtain_bottom.color = Color(0.04, 0.05, 0.06, 0.98)
	_curtain_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain_bottom.visible = false
	_curtain_layer.add_child(_curtain_bottom)


func _build_t01_west_portal_visual_and_area() -> void:
	# 西村口外的官道，位置和 world_regions.json 里的 portal_to_heifeng 一致
	t01_portal_root = Node3D.new()
	t01_portal_root.name = "T01WestPortalRoot"
	main_root.add_child(t01_portal_root)

	var p_pos := Vector3(-43.0, 0.67, -3.3)

	# Genuine Area3D portal node (zero physics blocking, collision_layer=0, collision_mask=4 Player)
	var area := Area3D.new()
	area.name = "PortalArea3D_ToHeifeng"
	area.position = p_pos
	area.collision_layer = 0
	area.collision_mask = 4
	area.monitoring = true
	area.monitorable = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.45
	cs.shape = sph
	area.add_child(cs)
	t01_portal_root.add_child(area)

	# 官道北侧的木柱路牌
	SceneSign.post(t01_portal_root, "sign_heifeng_road", VillageLand.on_ground(Vector2(-46.6, -0.4)))

	# Subtle jade-gold ground beacon ring on cobblestone path at (-11.0, 0.685, 3.40) (untextured -> 0 pixel-audit issues)
	var ring_mi := MeshInstance3D.new()
	ring_mi.name = "PortalGroundBeacon"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.54
	torus.outer_radius = 0.64
	torus.rings = 20
	torus.ring_segments = 8
	ring_mi.mesh = torus
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(0.86, 0.78, 0.44, 0.55)
	ring_mi.material_override = ring_mat
	ring_mi.position = Vector3(p_pos.x, p_pos.y + 0.018, p_pos.z)
	ring_mi.scale = Vector3(1.0, 0.25, 1.0)
	ring_mi.layers = WaterSystem.LAYER_MAIN_ONLY
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t01_portal_root.add_child(ring_mi)


func _build_t01_wudang_portal_visual_and_area() -> void:
	# 渡口跳板边，坐客船去；位置和 world_regions.json 里的 portal_to_wudang 一致
	t01_wudang_portal_root = Node3D.new()
	t01_wudang_portal_root.name = "T01WudangPortalRoot"
	main_root.add_child(t01_wudang_portal_root)

	var p_pos := Vector3(25.3, 0.74, 10.9)
	var area := Area3D.new()
	area.name = "PortalArea3D_ToWudang"
	area.position = p_pos
	area.collision_layer = 0
	area.collision_mask = 4
	area.monitoring = true
	area.monitorable = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.15
	cs.shape = sph
	area.add_child(cs)
	t01_wudang_portal_root.add_child(area)

	# 岸边立一块去处的牌子
	SceneSign.post(t01_wudang_portal_root, "sign_wudang", VillageLand.on_ground(Vector2(23.9, 5.0)), 0.7)


func _rebuild_active_region_triggers(region_id: String) -> void:
	active_portals.clear()
	active_encounters.clear()

	if dynamic_trigger_root != null and is_instance_valid(dynamic_trigger_root):
		dynamic_trigger_root.get_parent().remove_child(dynamic_trigger_root)
		dynamic_trigger_root.free()
		dynamic_trigger_root = null

	if not regions_by_id.has(region_id):
		return
	var r: Dictionary = regions_by_id[region_id]

	var portals: Array = r.get("portals", [])
	for p in portals:
		if p is Dictionary:
			var pd: Dictionary = p
			# Skip disabled waterway placeholder on pier so it never steals pier tea-drinking prompt!
			if str(pd.get("portal_id", "")) == "portal_pier_fasttravel" and not bool(pd.get("enabled", false)):
				continue
			active_portals.append(pd)

	var encs: Array = r.get("encounter_triggers", [])
	for e in encs:
		if e is Dictionary:
			active_encounters.append(e)

	if region_id != "T01_watertown_proto":
		dynamic_trigger_root = Node3D.new()
		dynamic_trigger_root.name = "RegionTriggers_" + region_id
		main_root.add_child(dynamic_trigger_root)

		for pd in active_portals:
			var tp: Array = pd.get("trigger_pos", [0, 0, 0])
			var area := Area3D.new()
			area.name = "PortalArea3D_" + str(pd.get("portal_id", "p"))
			area.position = Vector3(float(tp[0]), float(tp[1]), float(tp[2]))
			area.collision_layer = 0
			area.collision_mask = 4
			area.monitoring = true
			area.monitorable = false
			var cs := CollisionShape3D.new()
			var sph := SphereShape3D.new()
			sph.radius = float(pd.get("trigger_radius", 1.45))
			cs.shape = sph
			area.add_child(cs)
			dynamic_trigger_root.add_child(area)

		for ed in active_encounters:
			var ep: Array = ed.get("pos", [0, 0, 0])
			var area := Area3D.new()
			area.name = "EncounterArea3D_" + str(ed.get("encounter_id", "e"))
			area.position = Vector3(float(ep[0]), float(ep[1]), float(ep[2]))
			area.collision_layer = 0
			area.collision_mask = 4
			area.monitoring = true
			area.monitorable = false
			var cs := CollisionShape3D.new()
			var sph := SphereShape3D.new()
			sph.radius = float(ed.get("trigger_radius", 3.2))
			cs.shape = sph
			area.add_child(cs)
			dynamic_trigger_root.add_child(area)
		if active_encounters.any(func(ed: Dictionary) -> bool: return ed.has("actors")):
			var beasts := WildBeasts.new()
			dynamic_trigger_root.add_child(beasts)
			beasts.setup(self, active_encounters, player.walkable_height_provider if player != null else Callable())


func _set_shared_water_visible(vis: bool) -> void:
	var env := main_root.get_node_or_null("Environment") as Node3D
	if env == null:
		return
	var land := main_root.get("village_land") as VillageLand
	var village := land != null and land.visible
	for n in SHARED_WATER_NODES:
		var sub := env.get_node_or_null(n) as Node3D
		if sub != null:
			sub.visible = vis and (n == "CuihuWater" or not village) # 翠湖有自己的湖底和远山
			if n == "DistantInkMountains" and _region_has_own_vista():
				sub.visible = false


## 这张图自己摆了远景（FarVista），那排共用的水墨山就收起来，免得挡在前面；打起来以后棋盘照旧用它
func _region_has_own_vista() -> bool:
	return bool((regions_by_id.get(current_region_id, {}) as Dictionary).get("own_vista", false)) and not bool(main_root.get("in_battle_mode"))


func region_uses_shared_water(region_id: String) -> bool:
	var r: Dictionary = regions_by_id.get(region_id, {})
	return bool(r.get("uses_shared_water", false))


func set_shared_water_visible(vis: bool) -> void:
	_set_shared_water_visible(vis)


## 区域级跟随镜头参数覆盖（world_regions.json 的 camera_follow，内景专用近景视角），没有就返回空
func get_region_camera_follow() -> Dictionary:
	return (regions_by_id.get(current_region_id, {}) as Dictionary).get("camera_follow", {})


## 当前区域的地标交互点，给对话管理器做 [E] 仲裁。区域脚本提供 get_nearby_point 时用它（洛阳）；
## 否则用 world_regions.json 里的 facility_anchors（武当等门派驻地），提示文字可由内容系统改写或隐藏
func get_nearby_region_point(player_pos: Vector3) -> Dictionary:
	if active_region_script_ref != null and is_instance_valid(active_region_script_ref) and active_region_script_ref.has_method("get_nearby_point"):
		return active_region_script_ref.call("get_nearby_point", player_pos)
	return _nearby_facility_anchor(player_pos)


func interact_region_point(point_id: String) -> bool:
	if active_region_script_ref != null and is_instance_valid(active_region_script_ref) and active_region_script_ref.has_method("interact_point"):
		return bool(active_region_script_ref.call("interact_point", point_id))
	for fa in (regions_by_id.get(current_region_id, {}) as Dictionary).get("facility_anchors", []):
		if str((fa as Dictionary).get("facility_id", "")) == point_id:
			region_point_triggered.emit(current_region_id, point_id)
			return true
	if _extra_points().any(func(ep: Dictionary) -> bool: return str(ep["facility_id"]) == point_id):
		region_point_triggered.emit(current_region_id, point_id)
		return true
	return false


## 内容系统改写设施提示：Callable(region_id, facility_id, default_label) -> String，返回空串表示此处不可交互
var facility_prompt_provider: Callable = Callable()
## 差事临时摆在图上的交互点：Callable(region_id) -> Array[Dictionary]，格式同 facility_anchors，提示文字原样用
var extra_points_provider: Callable = Callable()
## 这张图的季节跟谁走：Callable(region_id) -> {"season", "night"}，返回空字典就用 world_regions.json 里写的
var atmosphere_provider: Callable = Callable()
var _weather_forced := ""


func _nearby_facility_anchor(player_pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 999.0
	for fa_v in (regions_by_id.get(current_region_id, {}) as Dictionary).get("facility_anchors", []):
		var fa: Dictionary = fa_v
		var pa: Array = fa.get("pos", [0, 0, 0])
		var p := Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
		# half_x：横着一长条的交互点（通铺），从头到尾都算
		var dx := maxf(0.0, absf(player_pos.x - p.x) - float(fa.get("half_x", 0.0)))
		var d := Vector2(dx, player_pos.z - p.z).length()
		if d > float(fa.get("radius", 1.5)) or d >= best_d:
			continue
		var fid := str(fa.get("facility_id", ""))
		var prompt := str(fa.get("label", fid))
		if facility_prompt_provider.is_valid():
			prompt = str(facility_prompt_provider.call(current_region_id, fid, prompt))
		if prompt == "":
			continue
		best_d = d
		best = {"id": fid, "pos": p, "prompt": prompt}
	for ep: Dictionary in _extra_points():
		var at := Vector3(float(ep["pos"][0]), float(ep["pos"][1]), float(ep["pos"][2]))
		var near := Vector2(player_pos.x - at.x, player_pos.z - at.z).length()
		if near <= float(ep["radius"]) and near < best_d:
			best_d = near
			best = {"id": str(ep["facility_id"]), "pos": at, "prompt": str(ep["label"])}
	return best


func _extra_points() -> Array:
	return extra_points_provider.call(current_region_id) if extra_points_provider.is_valid() else []


## 换季、入夜之后把当前这张图的天色重算一遍（没人管的图不动）
func refresh_atmosphere() -> void:
	if atmosphere_system == null or not atmosphere_provider.is_valid():
		return
	var over: Dictionary = atmosphere_provider.call(current_region_id)
	if over.is_empty():
		_force_weather("")
		if _night_forced: # 没人再要求天黑，回到这张图平时的天色
			_night_forced = false
			atmosphere_system.set_dusk(bool((get_region_data(current_region_id).get("default_atmosphere", {}) as Dictionary).get("is_dusk", false)), true)
		return
	var season := int(AtmosphereSystem.Season.get(str(over["season"])))
	var turned := atmosphere_system.current_season != season
	if turned:
		atmosphere_system.set_season(season, true)
	_force_weather(str(over.get("weather", "")))
	if turned:
		atmosphere_system.snap_particles() # 新一季的花叶当场就满了，上一季的不能还飘着
	var night := bool(over["night"])
	if night != _night_forced or night and not atmosphere_system.is_dusk: # 读档会直接改天色，和这边记的对不上时也重设
		_night_forced = night
		atmosphere_system.set_dusk(night or bool((get_region_data(current_region_id).get("default_atmosphere", {}) as Dictionary).get("is_dusk", false)), true)


## 剧情里临时下的雨；空字符串是雨停了，回到这张图平时的天气
func _force_weather(what: String) -> void:
	if what == _weather_forced:
		return
	_weather_forced = what
	var normal := str((get_region_data(current_region_id).get("default_atmosphere", {}) as Dictionary).get("weather", "CLEAR"))
	atmosphere_system.set_weather(int(AtmosphereSystem.Weather.get(what if what != "" else normal)), true)


## 区域级镜头景深覆盖（world_regions.json 的 camera_dof），没有就返回空
func get_region_camera_dof() -> Dictionary:
	return (regions_by_id.get(current_region_id, {}) as Dictionary).get("camera_dof", {})


func is_transition_busy() -> bool:
	return _transition_busy


func get_region_data(region_id: String) -> Dictionary:
	return regions_by_id.get(region_id, {})


func get_nearby_portal(player_pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 999.0
	for pd in active_portals:
		if not is_portal_shown(pd):
			continue
		var tp: Array = pd.get("trigger_pos", [0, 0, 0])
		var rad := float(pd.get("trigger_radius", 1.45))
		# trigger_half_x：横着一条的触发带（路口、石阶），整条路宽都算
		var dx := maxf(0.0, absf(player_pos.x - float(tp[0])) - float(pd.get("trigger_half_x", 0.0)))
		var d := Vector2(dx, player_pos.z - float(tp[2])).length()
		if d <= rad and d < best_d:
			best_d = d
			best = pd
	return best


## 世界地图数据里写了 "requires": "sects_marked" 的路，问过清风使才有；已经去过那里的旧存档照常能走
func is_portal_shown(pd: Dictionary) -> bool:
	if str(pd.get("requires", "")) != "sects_marked":
		return true
	return visited_regions.has(str(pd.get("target_region", ""))) or (sects_marked.is_valid() and bool(sects_marked.call()))


func wudang_road_shown() -> bool:
	return (get_region_data("T01_watertown_proto").get("portals", []) as Array).any(func(pd: Dictionary) -> bool: return str(pd["portal_id"]) == "portal_to_wudang" and is_portal_shown(pd))


## 问完清风使、读完档之后，路口的石碑跟着出现或收起
func refresh_wudang_road() -> void:
	if t01_wudang_portal_root == null or current_region_id != "T01_watertown_proto":
		return
	var on := wudang_road_shown() and (t01_portal_root == null or t01_portal_root.visible)
	t01_wudang_portal_root.visible = on
	SceneSign.set_solid(t01_wudang_portal_root, on)


## 走进去就切图的出入口（world_regions.json 里 "auto": true）。刚到这张图时先不生效，离开触发范围后才算，免得来回弹
var _auto_portal_armed: bool = false


func _physics_process(_delta: float) -> void:
	if player == null or _transition_busy:
		return
	if not bool(main_root.get("in_battle_mode")):
		_sync_area_header()
	var pd := get_nearby_portal(player.position)
	if pd.is_empty() or not bool(pd.get("auto", false)):
		_auto_portal_armed = true
		return
	if active_region_script_ref != null and active_region_script_ref.has_method("passes_by") and bool(active_region_script_ref.call("passes_by", pd)):
		return
	if not _auto_portal_armed or player.controls_locked or bool(main_root.get("in_battle_mode")):
		return
	_auto_portal_armed = false
	interact_portal(pd)


## 这处遭遇眼下还在不在：打过不再来的看 cleared_encounters；写了 daily_key 的（后山野兽）当天打赢就没了，隔天再来
func is_encounter_present(ed: Dictionary) -> bool:
	if encounters_off: # 夜里演支线，山上的野兽先收起来
		return false
	if cleared_encounters.get(str(ed.get("encounter_id", "")), false):
		return false
	var key := str(ed.get("daily_key", ""))
	return key == "" or not daily_usage.is_valid() or int(daily_usage.call(key)) < 1


func get_nearby_encounter(player_pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 999.0
	for ed in active_encounters:
		if not is_encounter_present(ed):
			continue
		var ep: Array = ed.get("pos", [0, 0, 0])
		var rad := float(ed.get("trigger_radius", 3.2))
		var d := Vector2(player_pos.x - float(ep[0]), player_pos.z - float(ep[2])).length()
		if d <= rad and d < best_d:
			best_d = d
			best = ed
	return best


func interact_portal(portal: Dictionary, immediate: bool = false) -> bool:
	if portal.is_empty():
		return false
	if not bool(portal.get("enabled", true)):
		var msg := str(portal.get("blocked_message", "前方道路尚未开放。"))
		portal_blocked.emit(str(portal.get("portal_id", "")), msg)
		return true
	var guard_msg := str(portal_guard.call(portal)) if portal_guard.is_valid() else ""
	if guard_msg != "":
		portal_blocked.emit(str(portal.get("portal_id", "")), guard_msg)
		return true
	var target_r := str(portal.get("target_region", ""))
	var target_s := str(portal.get("target_spawn", "default"))
	if portal.has("days") and not _transition_busy and target_r in PLAYABLE_REGIONS: # 坐船也要花日子
		main_root.game_state.advance_day(int(portal["days"]))
	return travel_to(target_r, target_s, immediate)


func trigger_encounter(encounter_id: String) -> bool:
	if encounter_id == "" or cleared_encounters.get(encounter_id, false):
		return false
	var meta: Dictionary = {"encounter_id": encounter_id, "region_id": current_region_id}
	for ed in active_encounters:
		if str(ed.get("encounter_id", "")) == encounter_id:
			if not is_encounter_present(ed): # 今天已经打赢过
				return false
			meta = ed.duplicate()
			meta["region_id"] = current_region_id
			break
	encounter_triggered.emit(encounter_id, meta)
	return true


func mark_encounter_cleared(encounter_id: String) -> void:
	cleared_encounters[encounter_id] = true
	if active_region_script_ref != null and is_instance_valid(active_region_script_ref) and active_region_script_ref.has_method("set_encounter_cleared"):
		active_region_script_ref.call("set_encounter_cleared", encounter_id, true)


func is_encounter_cleared(encounter_id: String) -> bool:
	return bool(cleared_encounters.get(encounter_id, false))


func travel_to(target_region_id: String, spawn_id: String = "default", immediate: bool = false) -> bool:
	if _transition_busy:
		return false
	if not regions_by_id.has(target_region_id):
		push_error("WorldRouter: unknown region " + target_region_id)
		return false
	if not (target_region_id in PLAYABLE_REGIONS):
		portal_blocked.emit(target_region_id, "该区域将于后续阶段开放。")
		return false

	var from_id := current_region_id
	region_changing.emit(from_id, target_region_id)

	var apply_switch := func() -> void:
		_execute_region_switch(target_region_id, spawn_id)

	if immediate:
		apply_switch.call()
		transition_finished.emit(current_region_id)
		return true

	_play_ink_curtain_transition(apply_switch)
	return true


# ------------------------------------------------------------------ 存档（任务 #35）

## 上一次 restore_region 是否真的回到了存档里的区域（区域没了就退回起点，坐标和天气不能照搬）
var restored_exact: bool = false


func export_state() -> Dictionary:
	return {
		"region_id": current_region_id,
		"spawn_id": current_spawn_id,
		"luoyang_layout": LUOYANG_LAYOUT,
		"visited_regions": visited_regions.keys(),
		"cleared_encounters": cleared_encounters.keys().filter(func(k: Variant) -> bool: return bool(cleared_encounters[k])),
	}


## 立即切到存档所在区域并恢复去过的区域和已清遭遇。先恢复已清遭遇再搭场景，路障才不会又冒出来
## 旧存档里的区域如果已经并进别的图，换成新图和新坐标；其余原样返回
static func upgrade_world(d: Dictionary) -> Dictionary:
	var out := d.duplicate(true)
	if out.get("visited_regions") is Array:
		var seen: Array = []
		for rid in out["visited_regions"]:
			var now: Variant = (MERGED_REGIONS[str(rid)] as Array)[0] if MERGED_REGIONS.has(str(rid)) else rid
			if not seen.has(now):
				seen.append(now)
		out["visited_regions"] = seen
	var old := str(out.get("region_id", ""))
	if old == "C01_luoyang_city":
		_move_into_new_luoyang(out)
		return out
	if not MERGED_REGIONS.has(old):
		return out
	out["region_id"] = MERGED_REGIONS[old][0]
	var p: Variant = out.get("pos")
	if p is Array and (p as Array).size() == 3 and (p as Array).all(func(v: Variant) -> bool: return v is float or v is int):
		var at: Vector3 = MERGED_REGIONS[old][1]
		out["pos"] = [float(p[0]) + at.x, float(p[1]) + at.y, float(p[2]) + at.z]
	return out


## 存在旧洛阳里的：先判东西再判北，旧西坊的窄巷比旧北街还靠北
static func _move_into_new_luoyang(world: Dictionary) -> void:
	var v: Variant = world.get("luoyang_layout", 1)
	if (v is float or v is int) and int(v) >= LUOYANG_LAYOUT:
		return
	var p: Variant = world.get("pos")
	if (v is float or v is int) and int(v) >= 2:
		_step_off_moved_shops(world, p)
		world["luoyang_layout"] = LUOYANG_LAYOUT
		return
	var at := Vector2.ZERO
	if p is Array and (p as Array).size() == 3 and (p as Array).all(func(n: Variant) -> bool: return n is float or n is int):
		at = Vector2(float(p[0]), float(p[2]))
	var spot := "plaza"
	if at.x < -15.0:
		spot = "west_entry"
	elif at.x > 15.0:
		spot = "east_entry"
	elif at.y < -9.0:
		spot = "north_entry"
	world["spawn_id"] = spot
	world["pos"] = (LUOYANG_MOVED[spot] as Array).duplicate()
	world["luoyang_layout"] = LUOYANG_LAYOUT


## 铺面前后挪过位置：停在旧门口、旧台基上的，挪到门前街面上，免得落进新的墙和摆设中间；站不下时读档会送回出生点。
## 长坡、幽巷、两座城门前的石板道没动过，停在那儿的不挪
static func _step_off_moved_shops(world: Dictionary, p: Variant) -> void:
	if not (p is Array and (p as Array).size() == 3 and (p as Array).all(func(n: Variant) -> bool: return n is float or n is int)):
		return
	var x := float(p[0])
	var z := float(p[2])
	if x > -40.0 and x < 31.0 and absf(x) > 3.5 and z < -28.0 and z > -40.0:
		world["pos"] = [x, 4.45 if x < -17.0 else 4.0, -26.4]
	elif z < -4.4 and z > -10.0 and absf(x) > 3.2 and absf(x + 56.0) > 3.0 and absf(x - 81.0) > 3.7:
		world["pos"] = [x, 0.0, -2.4]


## 大图里分几处地名（world_regions.json 的 areas），返回 pos 所在那处；没分就返回空
func area_name(region_id: String, pos: Vector3) -> String:
	for a: Dictionary in (regions_by_id.get(region_id, {}) as Dictionary).get("areas", []):
		var r: Array = a["rect"]
		if pos.x >= float(r[0]) and pos.z >= float(r[1]) and pos.x <= float(r[2]) and pos.z <= float(r[3]):
			return str(a["name"])
	return ""


## 落位之后，大图的防雪范围和左上角地名都按人站的地方来
func sync_to_player_spot() -> void:
	_sync_region_hud_header(current_region_id)
	if active_region_node != null and active_region_node.has_method("sync_shelter"):
		active_region_node.call("sync_shelter")


## 走到大图里另一处时换掉左上角的地名
var _shown_area := ""


func _sync_area_header() -> void:
	var area := area_name(current_region_id, player.position)
	if area == _shown_area or area == "":
		return
	_shown_area = area
	_sync_region_hud_header(current_region_id)


func restore_region(d: Dictionary) -> void:
	visited_regions.clear()
	cleared_encounters.clear()
	if d.get("visited_regions") is Array:
		for rid in d["visited_regions"]:
			if regions_by_id.has(str(rid)):
				visited_regions[str(rid)] = true
	if d.get("cleared_encounters") is Array:
		for eid in d["cleared_encounters"]:
			cleared_encounters[str(eid)] = true
	var rid := str(d.get("region_id", ""))
	restored_exact = rid in PLAYABLE_REGIONS and regions_by_id.has(rid)
	var target: String = rid if restored_exact else str(PLAYABLE_REGIONS[0])
	region_changing.emit(current_region_id, target)
	_execute_region_switch(target, str(d.get("spawn_id", "default")) if restored_exact else "default")


## 只借用墨幕：拉上后执行 on_midpoint，再拉开。读档用
func play_curtain(on_midpoint: Callable) -> bool:
	if _transition_busy:
		return false
	_play_ink_curtain_transition(on_midpoint)
	return true


func _play_ink_curtain_transition(on_midpoint: Callable) -> void:
	_transition_busy = true
	if player != null:
		player.controls_locked = true

	var vp_h := 720.0
	if get_viewport() != null:
		vp_h = maxf(360.0, get_viewport().get_visible_rect().size.y)
	var half_h := vp_h * 0.54

	_curtain_vignette.visible = true
	_curtain_top.visible = true
	_curtain_bottom.visible = true
	_curtain_top.offset_bottom = 0.0
	_curtain_bottom.offset_top = 0.0
	_curtain_vignette.color = Color(0.03, 0.04, 0.05, 0.0)

	var tw := create_tween()
	tw.tween_property(_curtain_top, "offset_bottom", half_h, CURTAIN_HALF_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_curtain_bottom, "offset_top", -half_h, CURTAIN_HALF_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_curtain_vignette, "color:a", 0.78, CURTAIN_HALF_DURATION)
	tw.tween_callback(on_midpoint)
	tw.tween_interval(CURTAIN_HOLD_DURATION)
	tw.tween_property(_curtain_top, "offset_bottom", 0.0, CURTAIN_HALF_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_curtain_bottom, "offset_top", 0.0, CURTAIN_HALF_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_curtain_vignette, "color:a", 0.0, CURTAIN_HALF_DURATION)
	tw.tween_callback(func():
		_curtain_vignette.visible = false
		_curtain_top.visible = false
		_curtain_bottom.visible = false
		_transition_busy = false
		if player != null:
			player.controls_locked = false
		transition_finished.emit(current_region_id)
	)


func _execute_region_switch(target_region_id: String, spawn_id: String) -> void:
	# 1. Cleanly tear down previous dynamic region (zero leaked nodes or shader refs!)
	_unload_active_dynamic_region()

	current_region_id = target_region_id
	current_spawn_id = spawn_id
	visited_regions[target_region_id] = true

	var r: Dictionary = regions_by_id[target_region_id]

	# 2. Activate target region visuals, collisions & walkable height provider
	var uses_water := region_uses_shared_water(target_region_id)
	_set_shared_water_visible(uses_water)
	if atmosphere_system != null:
		atmosphere_system.set_t01_lotus_suppressed(not uses_water)
	var pending_region_env: Dictionary = {}
	var season_palette: Dictionary = {}
	if target_region_id == "T01_watertown_proto":
		_set_t01_world_active(true)
		if player != null:
			player.walkable_height_provider = Callable()
			player.t01_native_interacts_enabled = true
	elif target_region_id == "T02_heifeng_road_proto":
		_set_t01_world_active(false)
		var t02 := RegionHeifengRoad.new()
		main_root.add_child(t02)
		var ctx := t02.build()
		active_region_node = t02
		active_region_script_ref = t02
		if is_encounter_cleared("enc_bandit_heifeng_squad"):
			t02.set_encounter_cleared("enc_bandit_heifeng_squad", true)
		if atmosphere_system != null:
			atmosphere_system.register_region_materials(ctx["world_materials"], ctx["veg_materials"])
		if player != null:
			player.walkable_height_provider = Callable(RegionHeifengRoad, "sample_walkable_height")
			player.t01_native_interacts_enabled = false
	elif target_region_id == "C01_luoyang_city":
		_set_t01_world_active(false)
		var c01 := RegionLuoyangCity.new()
		c01.player = player
		main_root.add_child(c01)
		var c01_ctx := c01.build()
		c01.interaction_triggered.connect(func(pid: String) -> void: region_point_triggered.emit(target_region_id, pid))
		season_palette = RegionLuoyangCity.SEASON_PALETTE
		c01.enter_interior_requested.connect(func(tr: String, ts: String) -> void: travel_to(tr, ts, false))
		active_region_node = c01
		active_region_script_ref = c01
		if atmosphere_system != null:
			atmosphere_system.register_region_materials(c01_ctx["world_materials"], c01_ctx["veg_materials"])
		if player != null:
			player.walkable_height_provider = Callable(RegionLuoyangCity, "sample_walkable_height")
			player.t01_native_interacts_enabled = false
	elif target_region_id == "C01_ly_south_gate":
		_set_t01_world_active(false)
		var sg := RegionLuoyangSouthGate.new()
		sg.player = player
		main_root.add_child(sg)
		var sg_ctx := sg.build()
		sg.interaction_triggered.connect(func(pid: String) -> void: region_point_triggered.emit(target_region_id, pid))
		season_palette = RegionLuoyangCity.SEASON_PALETTE
		active_region_node = sg
		active_region_script_ref = sg
		if atmosphere_system != null:
			atmosphere_system.register_region_materials(sg_ctx["world_materials"], sg_ctx["veg_materials"])
		if player != null:
			player.walkable_height_provider = Callable(RegionLuoyangSouthGate, "sample_walkable_height")
			player.t01_native_interacts_enabled = false
	elif target_region_id == "W00_world_map":
		_set_t01_world_active(false)
		var wm := RegionWorldMap.new()
		wm.player = player
		wm.router = self
		main_root.add_child(wm)
		var wm_ctx := wm.build()
		active_region_node = wm
		active_region_script_ref = wm
		if atmosphere_system != null:
			atmosphere_system.register_region_materials(wm_ctx["world_materials"], wm_ctx["veg_materials"])
		if player != null:
			player.walkable_height_provider = Callable(RegionWorldMap, "sample_walkable_height")
			player.t01_native_interacts_enabled = false
	elif target_region_id in LUOYANG_INTERIOR_REGIONS:
		_set_t01_world_active(false)
		if target_region_id == "C01_ly_wuguan_yard": # 露天的院子，和街上一样的光
			season_palette = RegionLuoyangCity.SEASON_PALETTE
		var ly_int := RegionLuoyangInterior.new()
		main_root.add_child(ly_int)
		var ictx := ly_int.build(target_region_id, player)
		ly_int.wuguan_spar_requested.connect(func() -> void: wuguan_spar_requested.emit())
		ly_int.toast_requested.connect(func(msg: String) -> void: interior_toast_requested.emit(msg))
		active_region_node = ly_int
		active_region_script_ref = ly_int
		pending_region_env = ictx.get("env_override", {}) as Dictionary
		if atmosphere_system != null:
			atmosphere_system.register_region_materials(
				ictx["world_materials"],
				ictx["veg_materials"],
				ictx.get("shelter_min", Vector3(-12.0, -2.0, -12.0)),
				ictx.get("shelter_max", Vector3(12.0, 10.0, 12.0))
			)
		if player != null:
			player.walkable_height_provider = RegionLuoyangInterior.walkable_callable_for(target_region_id)
			player.t01_native_interacts_enabled = false
	elif target_region_id == "S05_wudang_mountain":
		_set_t01_world_active(false)
		var wd := RegionWudangMountain.new()
		wd.player = player
		main_root.add_child(wd)
		var wctx := wd.build()
		active_region_node = wd
		active_region_script_ref = wd
		if atmosphere_system != null:
			atmosphere_system.register_region_materials(
				wctx["world_materials"],
				wctx["veg_materials"],
				wctx.get("shelter_min", Vector3(999.0, 999.0, 999.0)),
				wctx.get("shelter_max", Vector3(999.0, 999.0, 999.0))
			)
		if player != null:
			player.walkable_height_provider = Callable(RegionWudangMountain, "sample_walkable_height")
			player.t01_native_interacts_enabled = false
	elif target_region_id == "S05_wudang_wild":
		_set_t01_world_active(false)
		var wild := RegionWudangWild.new()
		wild.player = player
		main_root.add_child(wild)
		var wild_ctx := wild.build()
		active_region_node = wild
		active_region_script_ref = wild
		if atmosphere_system != null:
			atmosphere_system.register_region_materials(wild_ctx["world_materials"], wild_ctx["veg_materials"])
		if player != null:
			player.walkable_height_provider = Callable(RegionWudangWild, "sample_walkable_height")
			player.t01_native_interacts_enabled = false
	elif WUDANG_ROOMS.has(target_region_id):
		_set_t01_world_active(false)
		var room_script := load(str(WUDANG_ROOMS[target_region_id])) as GDScript
		var wa := room_script.new() as InteriorRoom
		wa.player = player
		main_root.add_child(wa)
		var actx: Dictionary = wa.call("build")
		pending_region_env = actx.get("env_override", {}) as Dictionary
		active_region_node = wa
		active_region_script_ref = wa
		if atmosphere_system != null:
			atmosphere_system.register_region_materials(
				actx["world_materials"],
				actx["veg_materials"],
				actx.get("shelter_min", Vector3(999.0, 999.0, 999.0)),
				actx.get("shelter_max", Vector3(999.0, 999.0, 999.0))
			)
		if player != null:
			player.walkable_height_provider = Callable(room_script, "sample_walkable_height")
			player.t01_native_interacts_enabled = false

	if active_region_node != null and atmosphere_system != null:
		atmosphere_system.at_cuihu = false
		atmosphere_system.region_snow_floor = AtmosphereSystem.SNOW_FLOOR if uses_water else float(WATERLINES.get(target_region_id, -1000.0))
		atmosphere_system.set_region_roofs(RoofMap.scan([active_region_node]))

	# 3. Rebuild portals & encounter trigger areas for target region
	_auto_portal_armed = false
	_rebuild_active_region_triggers(target_region_id)

	# 4. Position player at requested spawn & facing
	var spawns: Dictionary = r.get("spawns", {})
	var sp: Dictionary = spawns.get(spawn_id, {})
	if sp.is_empty() and not spawns.is_empty():
		sp = spawns[spawns.keys()[0]]
	if player != null and not sp.is_empty():
		var pos_arr: Array = sp.get("pos", [0.0, 0.65, 1.5])
		var fac_arr: Array = sp.get("facing", [1, 0])
		var target_pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		var facing_row := _facing_vec_to_row(Vector2(float(fac_arr[0]), float(fac_arr[1])))
		player.set_pose(target_pos, facing_row, 0)

	# 5. Apply target region's default atmosphere cleanly (+ region env override if applicable)
	var atmo: Dictionary = (r.get("default_atmosphere", {}) as Dictionary).duplicate()
	var over: Dictionary = atmosphere_provider.call(target_region_id) if atmosphere_provider.is_valid() else {}
	_night_forced = bool(over.get("night", false))
	_weather_forced = str(over.get("weather", ""))
	if not over.is_empty():
		atmo["season"] = over["season"]
		if over.has("weather"):
			atmo["weather"] = over["weather"]
		atmo["is_dusk"] = _night_forced or bool(atmo.get("is_dusk", false))
	if atmosphere_system != null:
		atmosphere_system.set_region_season_palette(season_palette)
		atmosphere_system.region_has_own_leaves = target_region_id in OWN_LEAVES
	if atmosphere_system != null and not atmo.is_empty():
		atmosphere_system.set_atmosphere_from_names(
			str(atmo.get("season", "SUMMER")),
			str(atmo.get("weather", "CLEAR")),
			bool(atmo.get("is_dusk", false)),
			true
		)
	if atmosphere_system != null:
		if not pending_region_env.is_empty():
			atmosphere_system.set_region_env_override(pending_region_env)
		else:
			atmosphere_system.clear_region_env_override()
		atmosphere_system.snap_particles() # 季节、天气都定了再清，上一张图的叶子和雪不带过来

	# 6. Sync HUD header & snap explore follow camera immediately
	sync_to_player_spot()
	if on_snap_camera.is_valid():
		on_snap_camera.call()

	region_changed.emit(target_region_id, spawn_id)


func _unload_active_dynamic_region() -> void:
	if atmosphere_system != null:
		atmosphere_system.clear_region_materials()
	if active_region_node != null and is_instance_valid(active_region_node):
		if active_region_node.get_parent() != null:
			active_region_node.get_parent().remove_child(active_region_node)
		active_region_node.free()
	active_region_node = null
	active_region_script_ref = null


## 翠湖自己的地面和湖底，和官道、战斗棋盘共用的那套湖底、远山两者只显示一个；湖面在翠湖要铺得更大
var _village_roofs: RoofMap = null # 翠湖一直在内存里，只扫一次


func _show_village(vis: bool) -> void:
	var land := main_root.get("village_land") as VillageLand
	if land == null:
		return
	land.visible = vis
	land.set_process(vis)
	land.collision_root.collision_layer = CollisionBuilder.LAYER_LOWER if vis else 0
	SceneSign.set_solid(land, vis)
	var env := main_root.get_node("Environment")
	var shared := region_uses_shared_water(current_region_id)
	(env.get_node("PondBed") as Node3D).visible = shared and not vis
	(env.get_node("DistantInkMountains") as Node3D).visible = shared and not vis and not _region_has_own_vista()
	var water := env.get_node("CuihuWater") as MeshInstance3D
	var area := VillageLand.LAKE if vis else Rect2(-26.0, -21.0, 52.0, 40.0)
	(water.mesh as PlaneMesh).size = area.size
	water.position = Vector3(area.get_center().x, 0.0, area.get_center().y)
	if vis and atmosphere_system != null:
		var mats: Dictionary = main_root.get("village_mats")
		atmosphere_system.register_region_materials(mats["world_materials"], mats["veg_materials"])
		if _village_roofs == null:
			_village_roofs = RoofMap.scan([land, main_root.get_node("Architecture")])
		atmosphere_system.at_cuihu = true
		atmosphere_system.region_snow_floor = AtmosphereSystem.SNOW_FLOOR
		atmosphere_system.set_region_roofs(_village_roofs)


func _set_t01_world_active(active: bool) -> void:
	_show_village(active)
	# Toggle T01 visuals (leaving shared CuihuWater, PondBed, DistantInkMountains & AtmosphereFX alive for T02 river!)
	var arch := main_root.get_node_or_null("Architecture") as Node3D
	if arch != null:
		arch.visible = active
	var env := main_root.get_node_or_null("Environment") as Node3D
	if env != null:
		for sub_name in ["TerrainBanks", "CliffsAndWaterfall", "BambooForest", "WeepingWillows", "LotusPond", "ForegroundFoliage", "WaterSurfaceMist"]:
			var sub := env.get_node_or_null(sub_name) as Node3D
			if sub != null:
				sub.visible = active
	var dummy := main_root.get_node_or_null("ExploreWoodDummy") as Node3D
	if dummy != null:
		dummy.visible = active
	if t01_portal_root != null:
		t01_portal_root.visible = active
		SceneSign.set_solid(t01_portal_root, active)
	if t01_wudang_portal_root != null:
		t01_wudang_portal_root.visible = active and wudang_road_shown()
		SceneSign.set_solid(t01_wudang_portal_root, t01_wudang_portal_root.visible)

	# Toggle T01 lights
	if main_root.get("lantern_lights") != null:
		for l in main_root.get("lantern_lights"):
			if l != null:
				l.visible = active
	var int_l: Variant = main_root.get("interior_light")
	if int_l != null:
		int_l.visible = active

	# Disable/restore T01 StaticBody3D collision layers so T01 walls NEVER collide invisibly in T02!
	var col_root := main_root.get_node_or_null("SceneCollisions") as Node3D
	if col_root != null:
		for c in col_root.get_children():
			if c is StaticBody3D:
				var sb := c as StaticBody3D
				if not active:
					if not _t01_saved_col_layers.has(sb.name):
						_t01_saved_col_layers[sb.name] = sb.collision_layer
					sb.collision_layer = 0
				else:
					if _t01_saved_col_layers.has(sb.name):
						sb.collision_layer = int(_t01_saved_col_layers[sb.name])


## 地图上的野兽按当前进度马上重摆一遍
func refresh_beasts() -> void:
	var beasts := dynamic_trigger_root.get_node_or_null("WildBeasts") as WildBeasts if is_instance_valid(dynamic_trigger_root) else null
	if beasts != null:
		beasts.refresh(true)
	if active_region_node is RegionWorldMap:
		(active_region_node as RegionWorldMap).folk.refresh_bands()


func set_active_explore_visible(vis: bool) -> void:
	if is_instance_valid(dynamic_trigger_root): # 野兽挂在这下面，不藏会站进战斗棋盘的背景里
		dynamic_trigger_root.visible = vis
	# Used by main.gd when entering/exiting BattleStage so EITHER T01 OR T02 hides & restores cleanly!
	if current_region_id == "T01_watertown_proto":
		_show_village(vis)
		var arch := main_root.get_node_or_null("Architecture") as Node3D
		if arch != null:
			arch.visible = vis
		var env := main_root.get_node_or_null("Environment") as Node3D
		if env != null:
			for sub_name in ["TerrainBanks", "CliffsAndWaterfall", "BambooForest", "WeepingWillows", "LotusPond", "ForegroundFoliage", "WaterSurfaceMist"]:
				var sub := env.get_node_or_null(sub_name) as Node3D
				if sub != null:
					sub.visible = vis
		var dummy := main_root.get_node_or_null("ExploreWoodDummy") as Node3D
		if dummy != null:
			dummy.visible = vis
		if t01_portal_root != null:
			t01_portal_root.visible = vis
		if t01_wudang_portal_root != null:
			t01_wudang_portal_root.visible = vis and wudang_road_shown()
		if main_root.get("lantern_lights") != null:
			for l in main_root.get("lantern_lights"):
				if l != null:
					l.visible = vis
		var int_l: Variant = main_root.get("interior_light")
		if int_l != null:
			int_l.visible = vis
	else:
		if active_region_node != null and is_instance_valid(active_region_node):
			active_region_node.visible = vis


func _sync_region_hud_header(region_id: String) -> void:
	if hud == null or not regions_by_id.has(region_id):
		return
	var r: Dictionary = regions_by_id[region_id]
	if region_id == "T01_watertown_proto":
		hud.set_region_header("翠湖小筑 · HD-2D", "Godot 4.7 Forward+ · 像素体素微缩实景")
	else:
		_shown_area = area_name(region_id, player.position)
		hud.set_region_header(str(r.get("display_name", region_id)) + ("·" + _shown_area if _shown_area != "" else ""), str(r.get("subtitle", "")))


static func _facing_vec_to_row(v: Vector2) -> int:
	if absf(v.x) >= absf(v.y):
		return 1 if v.x < 0.0 else 2
	return 3 if v.y < 0.0 else 0
