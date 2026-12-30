class_name SaveManager
extends Node

## 看板 #35：玩家可用的存档与读档（规则层，不含界面，界面见 system_page.gd）
## - 3 个手动档 + 1 个自动存档 + 前两局的自动存档，都在 save_dir 下的 JSON 文件
## - 角色 / 武学 / 门派由 GameStateStore.export_save_slot 导出；这里补上所在区域、位置、昼夜季节和已清遭遇（"world"），
##   任务进度由 DialogueQuestManager 自己挂进存档（"quests"）
## - 读档先整份校验再动手：文件坏了、版本太新都不碰当前进度

signal slot_saved(slot_id: String, is_auto: bool)
signal slot_loaded(slot_id: String)
signal save_failed(slot_id: String)

const SLOT_AUTO := "auto"
const SLOT_AUTO_PREV := "auto_prev"
const SLOT_AUTO_PREV2 := "auto_prev2"
const RETRY_SEC := 10.0 # 自动存档写失败后隔这么久再试
const MANUAL_SLOTS: Array[String] = ["slot_1", "slot_2", "slot_3"]
const ALL_SLOTS: Array[String] = ["auto", "slot_1", "slot_2", "slot_3", "auto_prev", "auto_prev2"]
const SLOT_LABELS := {
	"auto": "自动存档",
	"slot_1": "存档一",
	"slot_2": "存档二",
	"slot_3": "存档三",
	"auto_prev": "上一局自动存档",
	"auto_prev2": "再上一局自动存档",
}
const WORLD_KEY := "world"
const WORLD_SCHEMA := 1
## 键不固定、值必须是数字的字段
const NUMBER_MAPS: Array[String] = ["counts", "learned_internal_ranks", "learned_skill_ranks", "meridian_unlocked_counts", "meridian_allocations"]

var save_dir: String = GameStateStore.SAVE_DIR_DEFAULT
## 门禁和截图模式下关掉，免得测试数据写进玩家的存档
var autosave_enabled: bool = true
## 进度变化后静置这么久才写盘，把连着的几次变化合成一次
var autosave_settle_sec: float = 1.0

var main_root: Node3D
var player: PlayerController
var router: WorldRouter
var atmosphere: AtmosphereSystem
var game_state: GameStateStore
var martial: MartialMeridianSystem
var dq: DialogueQuestManager

var _dirty: bool = false
var _dirty_timer: float = 0.0
var _touched: bool = false # 本局有过进度变化或读过档：退出时才值得自动存一次
var _loading: bool = false
## 换了一局（新开局，或读了自动存档以外的档）：下一次自动存档前先把原来的自动存档挪到「上一局」
var _rotate_auto: bool = true
var _run_baseline: Dictionary = {} # 换局那一刻的进度，用来判断这一局有没有真的玩出东西


func setup(p_main: Node3D, p_player: PlayerController, p_router: WorldRouter, p_atmo: AtmosphereSystem,
		p_gs: GameStateStore, p_martial: MartialMeridianSystem, p_dq: DialogueQuestManager,
		p_sect: SectManager, p_director: SectStoryDirector) -> void:
	main_root = p_main
	player = p_player
	router = p_router
	atmosphere = p_atmo
	game_state = p_gs
	martial = p_martial
	dq = p_dq

	game_state.state_changed.connect(mark_dirty)
	martial.growth_changed.connect(mark_dirty)
	router.region_changed.connect(mark_dirty.unbind(2))
	dq.quest_accepted.connect(mark_dirty.unbind(1))
	dq.quest_updated.connect(mark_dirty.unbind(2))
	dq.quest_completed.connect(mark_dirty.unbind(2))
	dq.quest_tracked.connect(mark_dirty.unbind(1))
	for sig in SectPage.SECT_SIGNAL_ARGS.keys():
		p_sect.connect(str(sig), mark_dirty.unbind(int(SectPage.SECT_SIGNAL_ARGS[sig])))
	p_director.story_event.connect(mark_dirty.unbind(3))
	main_root.connect("encounter_finished", mark_dirty.unbind(2))
	begin_new_run()


# ------------------------------------------------------------------ 自动存档

func mark_dirty() -> void:
	if _loading:
		return
	_dirty = true
	_touched = true
	_dirty_timer = autosave_settle_sec


func _process(delta: float) -> void:
	if not _dirty or not autosave_enabled:
		return
	_dirty_timer -= delta
	if _dirty_timer <= 0.0 and can_save():
		autosave()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and autosave_enabled and _touched and not _loading:
		(main_root.get("battle_manager") as BattleManager)._restore_front_art()
		autosave()


## 换了一局：从现在的进度算起，玩出新东西之前不动已有的自动存档
func begin_new_run() -> void:
	_rotate_auto = true
	_run_baseline = _progress_of_current_run()
	_dirty = false
	_touched = false


## 返回 false 表示没写：写失败，或这一局还没有实际进度、不该顶掉上一局
func autosave() -> bool:
	_dirty = false
	if _rotate_auto:
		if FileAccess.file_exists(slot_path(SLOT_AUTO)) and _progress_of_current_run() == _run_baseline:
			return false
		if not _rotate_backups():
			save_failed.emit(SLOT_AUTO)
			_retry_later()
			return false
		# 备份已经挪好；就算下面写失败，重试时也不能再挪一遍
		_rotate_auto = false
	if not _write_slot(SLOT_AUTO):
		_retry_later()
		return false
	return true


func _retry_later() -> void:
	_dirty = true
	_dirty_timer = RETRY_SEC


## 除了人在哪、天气如何、几点存的、还剩多少精力，其余都算进度
func _progress_of_current_run() -> Dictionary:
	var d := build_slot(SLOT_AUTO).to_dict()
	d.erase("saved_at_iso")
	(d["character_data"] as Dictionary).erase("stamina")
	d["system_states"][WORLD_KEY] = {"cleared_encounters": d["system_states"][WORLD_KEY]["cleared_encounters"]}
	return d


## 上一局 -> 再上一局，自动存档 -> 上一局。坏文件不往后挪，免得冲掉好的备份
func _rotate_backups() -> bool:
	return _copy_slot(SLOT_AUTO_PREV, SLOT_AUTO_PREV2) and _copy_slot(SLOT_AUTO, SLOT_AUTO_PREV) if _worth_keeping(SLOT_AUTO) else true


func _worth_keeping(slot_id: String) -> bool:
	return str(read_slot(slot_id)["reason"]) in ["ok", "newer_version"]


func _copy_slot(from_id: String, to_id: String) -> bool:
	if not _worth_keeping(from_id):
		return true
	var tmp := _abs(slot_path(to_id)) + ".tmp"
	return DirAccess.copy_absolute(_abs(slot_path(from_id)), tmp) == OK \
		and DirAccess.rename_absolute(tmp, _abs(slot_path(to_id))) == OK


# ------------------------------------------------------------------ 能不能存 / 读

## 战斗、墨幕转场、对话和演出中都不存也不读：这些时候有还没结算的临时状态
func can_save() -> bool:
	if _loading or router.is_transition_busy() or dq.is_dialogue_open:
		return false
	if _river_bank() != Vector3.INF:
		return false # 坐渡船过江，人在水上
	var cs: CutscenePlayer = main_root.get("cutscene_player")
	if cs != null and cs.is_playing:
		return false
	var sd: SectStoryDirector = main_root.get("sect_story_director")
	if sd != null and sd.side.night:
		return false # 夜里的支线演到一半（包括跟着人走），天色和人都是临时的
	var dc: DayCurtain = main_root.get("day_curtain")
	if dc != null and dc.is_playing():
		return false # 过夜过场里存读都不行，否则那一天会算到别的存档头上
	return not bool(main_root.get("in_battle_mode")) and not bool(main_root.call("is_battle_transition_locked"))


## 正在大地图上坐渡船的话，返回上船的那个岸边；没坐船返回 INF
func _river_bank() -> Vector3:
	var land := router.active_region_node as RegionWorldMap if is_instance_valid(router.active_region_node) else null
	return WorldMapLand.on_ground(land.ferry.left_bank()) if land != null and land.ferry != null and land.ferry.riding else Vector3.INF


# ------------------------------------------------------------------ 存

func slot_path(slot_id: String) -> String:
	return "%s/%s.json" % [save_dir, slot_id]


func save_slot(slot_id: String) -> bool:
	if not MANUAL_SLOTS.has(slot_id) or not can_save():
		return false
	return _write_slot(slot_id)


func build_slot(slot_id: String) -> SaveSlotData:
	var slot := game_state.export_save_slot(slot_id, martial)
	slot.system_states[WORLD_KEY] = _export_world()
	return slot


func _write_slot(slot_id: String) -> bool:
	var res := GameStateStore.write_slot_json(build_slot(slot_id), slot_path(slot_id))
	if not bool(res["ok"]):
		push_warning("SaveManager: 写存档失败 %s" % str(res))
		save_failed.emit(slot_id)
		return false
	slot_saved.emit(slot_id, slot_id == SLOT_AUTO)
	return true


func _export_world() -> Dictionary:
	var pos := player.position
	var facing := player.facing_row
	if bool(main_root.get("in_battle_mode")):
		pos = main_root.get("_saved_explore_pos")
		facing = int(main_root.get("_saved_explore_facing"))
	elif player.state == PlayerController.State.SIT:
		pos = player.safe_stand_pos
	elif _river_bank() != Vector3.INF: # 在江心直接关窗口：记成还没上船
		pos = _river_bank()
	var d := router.export_state()
	d["schema_version"] = WORLD_SCHEMA
	d["pos"] = [pos.x, pos.y, pos.z]
	d["facing_row"] = facing
	d["season"] = atmosphere.current_season
	d["weather"] = atmosphere.current_weather
	d["is_dusk"] = atmosphere.is_dusk
	var sd: SectStoryDirector = main_root.get("sect_story_director")
	if sd != null and sd.side.night and not sd.region_atmosphere(router.current_region_id).is_empty(): # 屋里不跟着山上换天色。夜戏里直接关窗口也会存一份：天色记平时的，别把这一夜带进存档
		var normal: Dictionary = router.get_region_data(router.current_region_id).get("default_atmosphere", {})
		d["weather"] = int(AtmosphereSystem.Weather.get(str(normal.get("weather", "CLEAR"))))
		d["is_dusk"] = bool(normal.get("is_dusk", false)) or sd.field.is_night(sd._sect_for_region(router.current_region_id)) # 正领着夜里巡山的差事，天本来就黑
		if sd.side.rain: # 那场雨按秋天的样子下，日子可能已经入冬
			d["season"] = int(AtmosphereSystem.Season.get(["SPRING", "SUMMER", "AUTUMN", "WINTER"][GameStateStore.season_of(sd._game_get("world_calendar", {"season_index": 3, "day": 31}))]))
	d["qi_style"] = player.qi_style_index
	return d


# ------------------------------------------------------------------ 读

## 只读文件并校验，不改任何状态。返回 {"ok", "reason", "slot"}；reason：empty / corrupt / newer_version
func read_slot(slot_id: String) -> Dictionary:
	var path := slot_path(slot_id)
	if not FileAccess.file_exists(path):
		return {"ok": false, "reason": "empty"}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary):
		return {"ok": false, "reason": "corrupt"}
	var raw: Dictionary = json.data
	var ver: Variant = raw.get("schema_version")
	if not (ver is float or ver is int):
		return {"ok": false, "reason": "corrupt"}
	if int(ver) > SaveSlotData.CURRENT_SCHEMA_VERSION:
		return {"ok": false, "reason": "newer_version"}
	var cd: Variant = raw.get("character_data")
	if not (cd is Dictionary) or not (cd as Dictionary).has("character_name") or not _types_match(raw, _type_template()):
		return {"ok": false, "reason": "corrupt"}
	return {"ok": true, "reason": "ok", "slot": SaveSlotData.from_dict(raw)}


## 拿当前进度导出的样子当字段类型模板。全局标记内容不限；system_states 由各系统导入时自己逐项校验
func _type_template() -> Dictionary:
	var t := game_state.export_save_slot("template", martial).to_dict()
	t["global_flags"] = {}
	t["system_states"] = {}
	return t


## 存档里有的字段类型都要对得上（缺字段由导入给默认值）
static func _types_match(v: Variant, t: Variant, key: String = "") -> bool:
	if t is Dictionary:
		if not (v is Dictionary):
			return false
		for k in (v as Dictionary).keys():
			if key in NUMBER_MAPS:
				if not (v[k] is float or v[k] is int):
					return false
			elif (t as Dictionary).has(k) and not _types_match(v[k], t[k], str(k)):
				return false
		return true
	if t is Array:
		if not (v is Array):
			return false
		if not (t as Array).is_empty():
			for item in v:
				if not _types_match(item, t[0]):
					return false
		return true
	if t is int or t is float:
		return v is int or v is float
	return typeof(v) == typeof(t)


## 存档列表要显示的摘要。返回 {"slot_id", "label", "status", ...}；status 同 read_slot 的 reason
func describe_slot(slot_id: String) -> Dictionary:
	var out := {"slot_id": slot_id, "label": str(SLOT_LABELS.get(slot_id, slot_id)), "status": "empty", "saved_unix": 0}
	var res := read_slot(slot_id)
	out["status"] = str(res["reason"])
	if not bool(res["ok"]):
		return out
	var slot: SaveSlotData = res["slot"]
	var world: Dictionary = WorldRouter.upgrade_world(_dict(slot.system_states.get(WORLD_KEY)))
	var region := router.get_region_data(str(world.get("region_id", "")))
	out["character_name"] = GameStateStore.saved_name(slot.character_data)
	out["region_name"] = str(region.get("display_name", "未知之地"))
	var p: Variant = world.get("pos")
	if p is Array and (p as Array).size() == 3 and (p as Array).all(func(v: Variant) -> bool: return v is float or v is int): # 大图写清楚在哪一处，例如「武当山·后院」
		var spot := router.area_name(str(world.get("region_id", "")), Vector3(float(p[0]), float(p[1]), float(p[2])))
		if spot != "":
			out["region_name"] += "·" + spot
	out["calendar"] = _calendar_text(slot.world_calendar)
	out["sect"] = _sect_text(_dict(slot.system_states.get("sect")))
	out["saved_unix"] = int(Time.get_unix_time_from_datetime_string(slot.saved_at_iso)) if slot.saved_at_iso != "" else 0
	out["saved_text"] = _local_time_text(int(out["saved_unix"]))
	return out


## 最近一次存下的档，没有可读的档返回空串
func latest_slot() -> String:
	var best := ""
	var best_t := -1
	for sid in ALL_SLOTS:
		var d := describe_slot(sid)
		if str(d["status"]) == "ok" and int(d["saved_unix"]) > best_t:
			best_t = int(d["saved_unix"])
			best = sid
	return best


## 读档。返回 "ok" 或失败原因（empty / corrupt / newer_version / busy），失败时当前进度不变
func load_slot(slot_id: String, immediate: bool = false) -> String:
	if not can_save():
		return "busy"
	var res := read_slot(slot_id)
	if not bool(res["ok"]):
		return str(res["reason"])
	var slot: SaveSlotData = res["slot"]
	_loading = true
	if immediate:
		_apply_slot(slot, slot_id)
	else:
		router.play_curtain(func() -> void: _apply_slot(slot, slot_id))
	return "ok"


## 顺序有讲究：先切区域、再导入各系统。切区域会触发任务推进和追杀掷骰，它们落在旧进度上，随后被存档整体覆盖，
## 读档本身就不会推进任务或招来伏击
func _apply_slot(slot: SaveSlotData, slot_id: String) -> void:
	_loading = true
	var w: Dictionary = WorldRouter.upgrade_world(_dict(slot.system_states.get(WORLD_KEY)))
	var dc: DayCurtain = main_root.get("day_curtain")
	if dc != null:
		dc.abort()
	router.restore_region(w)
	var imported := game_state.import_save_slot(slot, martial)
	(main_root.get("newbie_village") as NewbieVillage).on_save_loaded() # 翠湖的镖车、天色先按读进来的进度摆好，再看人能不能站
	_apply_world(w)
	_loading = false
	_dirty = false
	_touched = true
	if slot_id == SLOT_AUTO:
		_rotate_auto = false
	else:
		begin_new_run()
	if not imported: # read_slot 已经挡掉坏档，走到这里说明校验有漏
		push_error("SaveManager: 导入存档失败 %s" % slot_id)
		dq.show_toast("读档失败")
		return
	dq.show_toast("已读取：%s" % str(SLOT_LABELS.get(slot_id, slot_id)))
	slot_loaded.emit(slot_id)


func _apply_world(w: Dictionary) -> void:
	router.refresh_beasts() # 切区域时用的还是旧进度，按读进来的进度重新看谁在
	var p: Variant = w.get("pos")
	if router.restored_exact and p is Array and (p as Array).size() == 3:
		var pos := Vector3(_num(p[0]), _num(p[1]), _num(p[2]))
		if can_stand_at(pos):
			player.set_pose(pos, int(_num(w.get("facing_row", 0))), 0)
			router.sync_to_player_spot()
	if router.restored_exact and w.has("season"):
		atmosphere.set_season(int(_num(w.get("season"))), true)
		atmosphere.set_weather(int(_num(w.get("weather"))), true)
		atmosphere.set_dusk(bool(w.get("is_dusk") == true), true)
	router.refresh_atmosphere() # 旧存档换了年历，山上的季节按新日子来
	atmosphere.snap_particles()
	# 主修心法已经按脉象定好护体颜色；只有玩家自己换过功法颜色时才改回去
	var style := int(_num(w.get("qi_style", player.qi_style_index)))
	if style != player.qi_style_index and player.qi_aura_vfx != null:
		player.qi_aura_vfx.set_style(style, true)
		player.qi_style_index = player.qi_aura_vfx.style_index
	main_root.call("_sync_qi_hud")
	if router.on_snap_camera.is_valid():
		router.on_snap_camera.call()


## 地图重做过的话，存档里的位置可能悬空，或者嵌在新的栏杆、柱子里：这时返回 false，留在出生点
func can_stand_at(pos: Vector3) -> bool:
	if not player.is_walkable_at(pos):
		return false
	var ground: float = player._sample_current_walkable_height(Vector2(pos.x, pos.z), player.t01_native_interacts_enabled and PlayerController.on_teahouse_floor(pos))
	if absf(ground - pos.y) >= 0.5:
		return false
	var place := router.active_region_node
	if place == null: # 翠湖不是切图出来的，一直在场景里
		place = router.main_root.get("village_land")
	if place == null:
		return true
	var hull := player.get_node("CollisionShape3D") as CollisionShape3D
	var cap := hull.shape as CapsuleShape3D
	var reach := cap.radius - 0.05 # 平时贴着墙站着存的档不算卡住
	var spine := cap.height * 0.5 - cap.radius
	var bodies := place.find_children("*", "StaticBody3D", true, false)
	if is_instance_valid(router.dynamic_trigger_root): # 站在地图上的野兽
		bodies.append_array(router.dynamic_trigger_root.find_children("*", "StaticBody3D", true, false))
	for body: StaticBody3D in bodies:
		if body.collision_layer & CollisionBuilder.LAYER_LOWER == 0 or body.is_in_group(SolidPerson.GROUP):
			continue
		for cs: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
			if cs.disabled:
				continue
			var inv := cs.global_transform.affine_inverse()
			for k in range(5):
				var q := inv * (Vector3(pos.x, ground, pos.z) + hull.position + Vector3(0.0, lerpf(-spine, spine, k / 4.0), 0.0))
				if _shape_distance(cs.shape, q) < reach:
					return false
	return true


## 点到碰撞体表面的距离，在里面是 0；场景里只用方块和圆柱
static func _shape_distance(shape: Shape3D, q: Vector3) -> float:
	if shape is BoxShape3D:
		var h := (shape as BoxShape3D).size * 0.5
		return Vector3(maxf(absf(q.x) - h.x, 0.0), maxf(absf(q.y) - h.y, 0.0), maxf(absf(q.z) - h.z, 0.0)).length()
	if shape is CylinderShape3D:
		var c := shape as CylinderShape3D
		return Vector2(maxf(Vector2(q.x, q.z).length() - c.radius, 0.0), maxf(absf(q.y) - c.height * 0.5, 0.0)).length()
	return INF


# ------------------------------------------------------------------ 工具

func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path)


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


static func _num(v: Variant) -> float:
	return float(v) if (v is float or v is int) and is_finite(float(v)) else 0.0


func _calendar_text(c: Dictionary) -> String:
	var yr := maxi(1, int(_num(c.get("year", 1))))
	return "%s · %s" % ["元年" if yr == 1 else "第%d年" % yr, GameStateStore.date_text({"season_index": int(_num(c.get("season_index", 0))), "day": int(_num(c.get("day", 1)))})]


func _sect_text(d: Dictionary) -> String:
	var states := _dict(d.get("states"))
	var sm: SectManager = main_root.get("sect_manager")
	for sid in states.keys():
		var status := str(_dict(states[sid]).get("status", SectManager.STATUS_NONE))
		if status != SectManager.STATUS_NONE and sm.sect_order.has(str(sid)):
			return "%s · %s" % [sm.get_sect(str(sid)).display_name, str(SectPage.STATUS_LABELS.get(status, status))]
	return "江湖散人"


func _local_time_text(unix_utc: int) -> String:
	if unix_utc <= 0:
		return ""
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var t := Time.get_datetime_dict_from_unix_time(unix_utc + bias)
	return "%d月%d日 %02d:%02d" % [t["month"], t["day"], t["hour"], t["minute"]]
