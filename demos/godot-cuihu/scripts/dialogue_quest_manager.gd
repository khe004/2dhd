class_name DialogueQuestManager
extends Node3D

## 通用 NPC 对话树、悬赏/见闻任务面板与 E 键交互仲裁器（任务 #5）：
## - 数据驱动加载 data/dialogues.json 与 data/quests.json，严格校验单页 <= 45 字与引用完整
## - 按当前区域动态生成/销毁符合 0.0175 m/px & foot_y=92 规范的古风像素法线 NPC（Layer 1）
## - 古风宣纸墨金 UI：底部对话分支窗（1/2/3 与鼠标点击）、右上角轻量任务追踪卡、O 键江湖行卷/堪舆面板
## - 优雅仲裁 E 键与提示浮标（礼让既有坐茶凳/演武交互，零回归 --verify-actions）

signal dialogue_opened(npc_id: String, dialogue_id: String)
signal dialogue_closed(npc_id: String)
signal quest_accepted(quest_id: String)
signal quest_updated(quest_id: String, step_index: int)
signal quest_completed(quest_id: String, rewards: Dictionary)
signal guide_dummy_requested()
signal encounter_requested(encounter_id: String)

enum QuestStatus {
	NOT_STARTED,
	ACTIVE,
	READY_TURNIN,
	COMPLETED,
}

const DIALOGUES_PATH := "res://data/dialogues.json"
const QUESTS_PATH := "res://data/quests.json"
const NPC_CATALOG_PATH := "res://data/npc_sprite_catalog.json"
const MAX_DIALOGUE_CHARS_PER_PAGE := 45
const SAVE_KEY := "quests"

# Loaded immutable definitions
var dialogues_schema_version: int = 0
var quests_schema_version: int = 0
var npcs_by_id: Dictionary = {}
var npc_catalog_by_id: Dictionary = {} # maps both catalog id & dialogue_npc_id -> entry dict
var npc_portrait_by_id: Dictionary = {} # maps both catalog id & dialogue_npc_id -> portrait filename
var dialogues_by_id: Dictionary = {}
var quests_by_id: Dictionary = {}
var quest_order: Array[String] = []

# 外部内容系统扩展点（任务 #15）：NPC 对话路由提供者、对话动作前缀处理器、运行时生成的对话
var route_providers: Dictionary = {} # provider name -> Callable(npc_id: String) -> String（返回 dialogue_id，空串表示不接管）
var action_handlers: Dictionary = {} # action 前缀（如 "sect:"）-> Callable(action_str: String)
var runtime_dialogue_ids: Dictionary = {} # 运行时注册的 dialogue_id -> true
const INDICATOR_HIDDEN := "-" # indicator_provider 返回它表示这个人头上什么都不显示
var presence_providers: Dictionary = {} # provider name -> Callable(npc_id: String) -> bool（这个 NPC 现在在不在场）
var indicator_providers: Dictionary = {} # provider name -> Callable(npc_id: String) -> String（"！" / "？" / ""）
var _pending_redirect_dialogue: String = "" # 动作处理器要求跳转到的对话（执行完动作后切过去）

# Runtime progression state（数值类奖励已完全消除双份副本，统一转发至 /root/GameState 唯一真理源）
var quest_states: Dictionary = {} # quest_id -> {status: QuestStatus, step_index: int, completed_steps: Array[String]}
var world_sects_marked: bool = false

# 外部只读兼容属性：统一转发至 /root/GameState，严禁在此维护本地数值副本
var martial_points: int:
	get:
		var gs := get_game_state()
		return gs.martial_points if gs != null else 0

var silver: int:
	get:
		var gs := get_game_state()
		return gs.silver if gs != null else 0

var morality: int:
	get:
		var gs := get_game_state()
		return gs.morality if gs != null else 0

var inventory_items: Array[String]:
	get:
		var gs := get_game_state()
		return gs.inventory_items if gs != null else ([] as Array[String])

# External references
var main_root: Node3D
var player: PlayerController
var hud: CuihuHUD
var world_router: WorldRouter
var game_state: GameStateStore = null
var martial_system: MartialMeridianSystem = null # 对话里传功授招用，main 接上

# Spawned 3D NPCs for current active region
var npcs_root: Node3D
var _released_npc_nodes: Array = [] # 交给剧情脚本退场的 NPC，可能已被对方释放
var active_npc_entries: Array[Dictionary] = [] # [{npc_id, data, node, mat, indicator_label, anim_t}]

# Active dialogue runtime state
var is_dialogue_open: bool = false
var active_dialogue_npc_id: String = ""
var active_dialogue_id: String = ""
var active_dialogue_node_id: String = ""
var active_dialogue_choices: Array[Dictionary] = []
var active_portrait_file: String = ""

# Active journal runtime state
var is_journal_open: bool = false
var journal_tab_index: int = 0 # 0 = 江湖行卷 (Quests), 1 = 江湖堪舆 (Regions & Sects)
var selected_quest_id: String = "q_bounty_heifeng_road"

# E-key arbitration state (never clobbers PlayerController native prompts!)
var _managing_prompt: bool = false
var _last_prompt_text: String = ""
var _hud_hidden_external: bool = false
var _in_battle_hidden: bool = false

# UI Nodes (CanvasLayer layer = 20)
var ui_layer: CanvasLayer
var ui_root: Control
var tracker_panel: PanelContainer
var tracker_title_lbl: Label
var tracker_step_lbl: Label
var dialogue_panel: PanelContainer
var dlg_speaker_lbl: Label
var dlg_title_lbl: Label
var dlg_portrait_rect: TextureRect
var dlg_body_lbl: Label
var dlg_choices_box: VBoxContainer
var dlg_continue_lbl: Label
var journal_overlay: ColorRect
var journal_panel: PanelContainer
var journal_tab_quests_btn: Button
var journal_tab_sects_btn: Button
var journal_quest_list_box: VBoxContainer
var journal_detail_box: VBoxContainer
var journal_sects_box: VBoxContainer
var journal_stats_lbl: Label
var toast_panel: PanelContainer
var toast_lbl: Label
var _toast_timer: float = 0.0


func setup(p_main: Node3D, p_player: PlayerController, p_hud: CuihuHUD, p_router: WorldRouter, p_game_state: GameStateStore = null) -> void:
	main_root = p_main
	player = p_player
	hud = p_hud
	world_router = p_router
	game_state = p_game_state if p_game_state != null else GameStateStore.get_singleton(self)

	player.npc_in_talk_range = func() -> bool: return not _get_nearest_npc().is_empty()

	_load_json_data()
	_init_quest_states()

	npcs_root = Node3D.new()
	npcs_root.name = "RegionNPCs"
	main_root.add_child(npcs_root)

	_build_ui()
	_respawn_npcs_for_region(world_router.current_region_id)
	_refresh_tracker_ui()
	_refresh_journal_ui()

	world_router.region_changed.connect(on_region_changed)
	world_router.portal_blocked.connect(_on_portal_blocked)
	var gs := get_game_state()
	if gs != null and not gs.state_changed.is_connected(_on_game_state_changed):
		gs.state_changed.connect(_on_game_state_changed)
	if gs != null:
		gs.register_save_provider(SAVE_KEY, export_state, import_state)


# ------------------------------------------------------------------ 存档（任务 #35）

func export_state() -> Dictionary:
	var quests: Dictionary = {}
	for qid in quest_states.keys():
		var st: Dictionary = quest_states[qid]
		quests[qid] = {
			"status": QuestStatus.keys()[int(st["status"])],
			"step_index": int(st["step_index"]),
			"completed_steps": (st["completed_steps"] as Array).duplicate(),
		}
	return {
		"schema_version": 1,
		"quests": quests,
		"selected_quest_id": selected_quest_id,
		"world_sects_marked": world_sects_marked,
	}


## 读档：先回到初始，再逐个任务恢复；旧存档没有这一项（空字典）就停在初始，未知任务和步骤丢弃
func import_state(d: Dictionary) -> void:
	_init_quest_states()
	world_sects_marked = d.get("world_sects_marked") == true
	var sel := str(d.get("selected_quest_id", ""))
	if quests_by_id.has(sel):
		selected_quest_id = sel
	var quests: Dictionary = d["quests"] if d.get("quests") is Dictionary else {}
	for qid in quest_states.keys():
		if not (quests.get(qid) is Dictionary):
			continue
		var raw: Dictionary = quests[qid]
		var steps: Array = (quests_by_id[qid] as Dictionary).get("steps", [])
		var st: Dictionary = quest_states[qid]
		st["status"] = int(QuestStatus.get(str(raw.get("status", "")), QuestStatus.NOT_STARTED))
		var idx: Variant = raw.get("step_index", 0)
		st["step_index"] = clampi(int(idx) if (idx is float or idx is int) else 0, 0, maxi(0, steps.size() - 1))
		if raw.get("completed_steps") is Array:
			for s in steps:
				var sid := str((s as Dictionary).get("step_id", ""))
				if (raw["completed_steps"] as Array).has(sid):
					(st["completed_steps"] as Array).append(sid)
	respawn_npcs() # 区域先于任务恢复，谁在场要按读进来的进度重算
	_refresh_tracker_ui()
	_refresh_journal_ui()
	_refresh_npc_indicators()


func get_game_state() -> GameStateStore:
	if game_state != null and is_instance_valid(game_state):
		return game_state
	var resolved := GameStateStore.get_singleton(self)
	if resolved != null:
		game_state = resolved
	return game_state


func _on_game_state_changed() -> void:
	_refresh_tracker_ui()
	if is_journal_open:
		_refresh_journal_ui()


func has_any_quest_progressed() -> bool:
	for qid in quest_states.keys():
		var st := int((quest_states[qid] as Dictionary).get("status", QuestStatus.NOT_STARTED))
		if st == QuestStatus.ACTIVE and not _quest_locks_origin(qid):
			continue
		if st != QuestStatus.NOT_STARTED:
			return true
	return false


## 新手引导进行中还能改出身，做完才锁（quests.json 的 locks_origin: false）
func _quest_locks_origin(quest_id: String) -> bool:
	return bool((quests_by_id[quest_id] as Dictionary).get("locks_origin", true))


func _load_json_data() -> void:
	npcs_by_id.clear()
	npc_catalog_by_id.clear()
	npc_portrait_by_id.clear()
	dialogues_by_id.clear()
	quests_by_id.clear()
	quest_order.clear()

	if FileAccess.file_exists(NPC_CATALOG_PATH):
		var c_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(NPC_CATALOG_PATH))
		if c_raw is Dictionary:
			for entry_v in (c_raw as Dictionary).get("npcs", []):
				if entry_v is Dictionary:
					var ce: Dictionary = entry_v
					var cid := str(ce.get("id", ""))
					var did := str(ce.get("dialogue_npc_id", ""))
					var pfile := str(ce.get("portrait", ""))
					if cid != "":
						npc_catalog_by_id[cid] = ce
						if pfile != "":
							npc_portrait_by_id[cid] = pfile
					if did != "":
						npc_catalog_by_id[did] = ce
						if pfile != "":
							npc_portrait_by_id[did] = pfile

	if FileAccess.file_exists(DIALOGUES_PATH):
		var d_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUES_PATH))
		if d_raw is Dictionary:
			var dd: Dictionary = d_raw
			dialogues_schema_version = int(dd.get("schema_version", 0))
			for n in dd.get("npcs", []):
				if n is Dictionary:
					var nd: Dictionary = n
					npcs_by_id[str(nd.get("npc_id", ""))] = nd
			var dlgs: Dictionary = dd.get("dialogues", {})
			for k in dlgs.keys():
				dialogues_by_id[str(k)] = dlgs[k]
	else:
		push_error("DialogueQuestManager: missing " + DIALOGUES_PATH)

	if FileAccess.file_exists(QUESTS_PATH):
		var q_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(QUESTS_PATH))
		if q_raw is Dictionary:
			var qd: Dictionary = q_raw
			quests_schema_version = int(qd.get("schema_version", 0))
			for q in qd.get("quests", []):
				if q is Dictionary:
					var qitem: Dictionary = q
					var qid := str(qitem.get("quest_id", ""))
					if qid != "":
						quests_by_id[qid] = qitem
						quest_order.append(qid)
	else:
		push_error("DialogueQuestManager: missing " + QUESTS_PATH)


func _init_quest_states() -> void:
	quest_states.clear()
	for qid in quest_order:
		quest_states[qid] = {
			"status": QuestStatus.NOT_STARTED,
			"step_index": 0,
			"completed_steps": [] as Array[String],
		}


func validate_data() -> Array[String]:
	var errs: Array[String] = []
	if dialogues_schema_version != 1:
		errs.append("dialogues.json schema_version expected 1, got %d" % dialogues_schema_version)
	if quests_schema_version != 1:
		errs.append("quests.json schema_version expected 1, got %d" % quests_schema_version)

	for req_npc in ["npc_master_zhou", "npc_sect_envoy", "npc_escort_zhao"]:
		if not npcs_by_id.has(req_npc):
			errs.append("dialogues.json missing required NPC: " + req_npc)

	for npc_id in npcs_by_id.keys():
		var nd: Dictionary = npcs_by_id[npc_id]
		var rid := str(nd.get("region_id", ""))
		if world_router != null and not world_router.regions_by_id.has(rid):
			errs.append("NPC %s references unknown region %s" % [npc_id, rid])
		for route in nd.get("dialogue_routes", []):
			var did := str((route as Dictionary).get("dialogue_id", ""))
			if did == "" and (route as Dictionary).has("provider"):
				continue # 没有兜底对话：provider 不接管时往下走
			if not dialogues_by_id.has(did) or runtime_dialogue_ids.has(did):
				errs.append("NPC %s route references unknown dialogue %s" % [npc_id, did])
		var sh_file := str(nd.get("sprite_sheet", ""))
		var nm_file := str(nd.get("normal_sheet", ""))
		if TextureLoader.load_tex(sh_file) == null:
			errs.append("NPC %s sprite_sheet missing: %s" % [npc_id, sh_file])
		if TextureLoader.load_tex(nm_file) == null:
			errs.append("NPC %s normal_sheet missing: %s" % [npc_id, nm_file])

	for did in dialogues_by_id.keys():
		var d: Dictionary = dialogues_by_id[did]
		errs.append_array(validate_dialogue_dict(str(did), d))

	if not quests_by_id.has("q_bounty_heifeng_road"):
		errs.append("quests.json missing required quest q_bounty_heifeng_road")
	for qid in quests_by_id.keys():
		var q: Dictionary = quests_by_id[qid]
		var giver := str(q.get("giver_npc", ""))
		var turnin := str(q.get("turnin_npc", ""))
		if giver != "" and not npcs_by_id.has(giver):
			errs.append("quest %s references unknown giver_npc %s" % [qid, giver])
		if turnin != "" and not npcs_by_id.has(turnin):
			errs.append("quest %s references unknown turnin_npc %s" % [qid, turnin])
		var steps: Array = q.get("steps", [])
		if steps.is_empty():
			errs.append("quest %s has no steps" % qid)

	return errs


## 单个对话的结构校验：起始节点、每页 <= 45 字、next / 分支指向存在的节点
func validate_dialogue_dict(did: String, d: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	var nodes: Dictionary = d.get("nodes", {})

	var start_n := str(d.get("start_node", ""))
	if not nodes.has(start_n):
		errs.append("dialogue %s missing start_node %s" % [did, start_n])
	for nid in nodes.keys():
		var node: Dictionary = nodes[nid]
		var txt := str(node.get("text", ""))
		if txt.is_empty():
			errs.append("dialogue %s.%s has empty text" % [did, nid])
		elif txt.length() > MAX_DIALOGUE_CHARS_PER_PAGE:
			errs.append("dialogue %s.%s exceeds %d chars (%d): %s" % [did, nid, MAX_DIALOGUE_CHARS_PER_PAGE, txt.length(), txt])
		var nxt := str(node.get("next", ""))
		if nxt != "" and not nodes.has(nxt):
			errs.append("dialogue %s.%s next points to missing node %s" % [did, nid, nxt])
		for ch in node.get("choices", []):
			var cd: Dictionary = ch
			var cnxt := str(cd.get("next", ""))
			if cnxt != "" and not nodes.has(cnxt):
				errs.append("dialogue %s.%s choice '%s' points to missing node %s" % [did, nid, str(cd.get("label", "")), cnxt])
			for key in ["fail_next", "daily_limit_next"]:
				var alt := str(cd.get(key, ""))
				if alt != "" and not nodes.has(alt):
					errs.append("dialogue %s.%s choice '%s' %s points to missing node %s" % [did, nid, str(cd.get("label", "")), key, alt])

	return errs


# ------------------------------------------------------------------ 内容系统扩展点（任务 #15）

## NPC 的 dialogue_routes 里写 {"provider": "<name>", "dialogue_id": "<静态兜底对话>"}，
## 走到这条路由时先问 provider，返回非空且已注册的 dialogue_id 就用它，否则用兜底对话；没写兜底对话就看下一条路由
func register_route_provider(provider_name: String, cb: Callable) -> void:
	route_providers[provider_name] = cb


## NPC 头顶 ！/？ 由内容系统决定（NPC 数据写 "indicator_provider": "<name>"）
func register_indicator_provider(provider_name: String, cb: Callable) -> void:
	indicator_providers[provider_name] = cb


## NPC 数据写 "presence_provider": "<name>"：只有返回 true 时才出现在场景里
func register_presence_provider(provider_name: String, cb: Callable) -> void:
	presence_providers[provider_name] = cb


func _is_npc_present(nd: Dictionary) -> bool:
	var provider := str(nd.get("presence_provider", ""))
	if provider == "":
		return true
	var cb: Callable = presence_providers.get(provider, Callable())
	return cb.is_valid() and bool(cb.call(str(nd.get("npc_id", ""))))


func respawn_npcs() -> void:
	_respawn_npcs_for_region(world_router.current_region_id)


func is_npc_spawned(npc_id: String) -> bool:
	return active_npc_entries.any(func(e: Dictionary) -> bool: return str(e["npc_id"]) == npc_id)


## 把 NPC 交给剧情脚本去演退场：不再能对话，节点由接手的一方释放
func release_npc_node(npc_id: String) -> Node3D:
	for i in range(active_npc_entries.size()):
		if str(active_npc_entries[i]["npc_id"]) == npc_id:
			var node: Node3D = active_npc_entries[i]["node"]
			(active_npc_entries[i]["indicator_label"] as Label3D).visible = false
			active_npc_entries.remove_at(i)
			_released_npc_nodes.append(node)
			return node
	return null


## 对话动作以某个前缀开头时（如 "sect:join:wudang"）整串交给处理器
func register_action_handler(prefix: String, cb: Callable) -> void:
	action_handlers[prefix] = cb


## 运行时生成的对话（门派日常、剧情分支等带动态文本的对话），同样做 45 字与节点引用校验，不合格拒收
func register_runtime_dialogue(dialogue_id: String, d: Dictionary) -> Array[String]:
	var errs := validate_dialogue_dict(dialogue_id, d)
	if errs.is_empty():
		dialogues_by_id[dialogue_id] = d
		runtime_dialogue_ids[dialogue_id] = true
	else:
		for e in errs:
			push_warning("DialogueQuestManager: runtime dialogue rejected: " + e)
	return errs


func get_npc_ids_in_region(region_id: String) -> Array[String]:
	var out: Array[String] = []
	for npc_id in npcs_by_id.keys():
		if str((npcs_by_id[npc_id] as Dictionary).get("region_id", "")) == region_id:
			out.append(str(npc_id))
	return out


func refresh_npc_indicators() -> void:
	_refresh_npc_indicators()


## 动作处理器里调用：当前选项执行完后不走 next，而是切到这段对话（同一个 NPC 继续说）
func redirect_dialogue(dialogue_id: String) -> void:
	# 只在对话开着时生效，免得残留到下一段无关对话里
	_pending_redirect_dialogue = dialogue_id if is_dialogue_open else ""


func _consume_redirect() -> bool:
	if _pending_redirect_dialogue == "":
		return false
	var did := _pending_redirect_dialogue
	_pending_redirect_dialogue = ""
	if not is_dialogue_open or not dialogues_by_id.has(did):
		return false
	active_dialogue_id = did
	active_dialogue_node_id = str((dialogues_by_id[did] as Dictionary).get("start_node", "n1"))
	_render_current_dialogue_node()
	return true


# ------------------------------------------------------------------ 3D NPCs
## 连同已交给剧情脚本、还在退场的 NPC 一起清掉
func _clear_active_npcs() -> void:
	for entry in active_npc_entries:
		(entry["node"] as Node3D).free()
	active_npc_entries.clear()
	for nd in _released_npc_nodes:
		if is_instance_valid(nd):
			nd.free()
	_released_npc_nodes.clear()


func _respawn_npcs_for_region(region_id: String) -> void:
	_clear_active_npcs()
	var pixel_shader := load("res://shaders/pixel_sprite_normal.gdshader") as Shader

	for npc_id in npcs_by_id.keys():
		var nd: Dictionary = npcs_by_id[npc_id]
		if str(nd.get("region_id", "")) != region_id or not _is_npc_present(nd):
			continue
		var pos_arr: Array = nd.get("pos", [0.0, 0.65, 0.0])
		var npc_node := Node3D.new()
		npc_node.name = "NPC_" + npc_id
		npc_node.position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		npcs_root.add_child(npc_node)

		# Sprite quad adhering strictly to PIXEL_SIZE=0.0175, 64x96, foot_y=92 (FEET_OFFSET_PX=45), Layer 1!
		var mi := MeshInstance3D.new()
		mi.name = "NPCSprite"
		var quad := QuadMesh.new()
		quad.size = Vector2(PlayerController.CELL_W_STD * PlayerController.PIXEL_SIZE, PlayerController.CELL_H * PlayerController.PIXEL_SIZE)
		mi.mesh = quad
		mi.position = Vector3(0.0, PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE, 0.0)
		mi.layers = WaterSystem.LAYER_ABOVE_WATER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

		var mat := ShaderMaterial.new()
		mat.shader = pixel_shader
		mat.set_shader_parameter("albedo_tex", TextureLoader.load_tex(str(nd.get("sprite_sheet", ""))))
		mat.set_shader_parameter("normal_tex", TextureLoader.load_tex(str(nd.get("normal_sheet", ""))))
		mat.set_shader_parameter("grid_size", Vector2(4.0, 4.0))
		mat.set_shader_parameter("frame_coords", Vector2(0.0, float(int(nd.get("facing_row", 0)))))
		mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
		mat.set_shader_parameter("normal_depth", 1.05)
		mat.set_shader_parameter("roughness_val", 0.85)
		mat.set_shader_parameter("specular_val", 0.12)
		mi.material_override = mat
		npc_node.add_child(mi)

		# Floating overhead nameplate (Layer 2 main camera only so text stays crisp & out of lake reflection)
		var name_lbl := Label3D.new()
		name_lbl.name = "Nameplate"
		name_lbl.text = str(nd.get("name", npc_id))
		name_lbl.position = Vector3(0.0, 1.48, 0.0)
		name_lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		name_lbl.font_size = 20
		name_lbl.pixel_size = 0.0052
		name_lbl.modulate = Color(0.96, 0.92, 0.78, 0.96)
		name_lbl.outline_modulate = Color(0.07, 0.09, 0.09, 0.95)
		name_lbl.outline_size = 7
		name_lbl.layers = WaterSystem.LAYER_MAIN_ONLY
		npc_node.add_child(name_lbl)

		# Quest beacon (! / ?) above nameplate
		var ind_lbl := Label3D.new()
		ind_lbl.name = "QuestIndicator"
		ind_lbl.text = ""
		ind_lbl.position = Vector3(0.0, 1.68, 0.0)
		ind_lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		ind_lbl.font_size = 24
		ind_lbl.pixel_size = 0.0062
		ind_lbl.outline_modulate = Color(0.10, 0.06, 0.04, 0.96)
		ind_lbl.outline_size = 8
		ind_lbl.layers = WaterSystem.LAYER_MAIN_ONLY
		npc_node.add_child(ind_lbl)

		active_npc_entries.append({
			"npc_id": npc_id,
			"data": nd,
			"node": npc_node,
			"mat": mat,
			"name_label": name_lbl,
			"indicator_label": ind_lbl,
			"base_row": int(nd.get("facing_row", 0)),
			"anim_t": float(active_npc_entries.size()) * 0.75,
		})

	_refresh_npc_indicators()


func _refresh_npc_indicators() -> void:
	for entry in active_npc_entries:
		var npc_id: String = entry["npc_id"]
		var nd: Dictionary = entry["data"]
		var ind: Label3D = entry["indicator_label"]
		if ind == null:
			continue
		var qid := str(nd.get("quest_indicator_quest", ""))
		var txt := ""
		var col := Color(0.98, 0.84, 0.34)
		if qid != "" and quest_states.has(qid):
			var st: int = int((quest_states[qid] as Dictionary)["status"])
			var qd: Dictionary = quests_by_id.get(qid, {})
			if npc_id == str(qd.get("giver_npc", "")) and st == QuestStatus.NOT_STARTED:
				txt = "！"
				col = Color(0.98, 0.82, 0.30)
			elif npc_id == str(qd.get("turnin_npc", "")) and st == QuestStatus.READY_TURNIN:
				txt = "？"
				col = Color(0.98, 0.86, 0.34)
			elif npc_id == str(qd.get("turnin_npc", "")) and st == QuestStatus.ACTIVE:
				txt = "？"
				col = Color(0.76, 0.80, 0.82)
			elif npc_id == "npc_escort_zhao" and st == QuestStatus.NOT_STARTED:
				txt = "！"
				col = Color(0.96, 0.62, 0.34)
		var ind_provider := str(nd.get("indicator_provider", ""))
		if ind_provider != "":
			var icb: Callable = indicator_providers.get(ind_provider, Callable())
			var from_provider := str(icb.call(npc_id)) if icb.is_valid() else ""
			if from_provider != "":
				txt = "" if from_provider == INDICATOR_HIDDEN else from_provider
				col = Color(0.98, 0.84, 0.34) if txt == "！" else Color(0.86, 0.90, 0.92)
		ind.text = txt
		ind.modulate = col
		ind.visible = txt != ""


func set_world_visible(vis: bool) -> void:
	_in_battle_hidden = not vis
	if npcs_root != null:
		npcs_root.visible = vis
	if not vis:
		if is_dialogue_open:
			close_dialogue()
		if is_journal_open:
			set_journal_visible(false)
		_clear_managed_prompt()
	_sync_ui_visibility()


func set_hud_visible(vis: bool) -> void:
	_hud_hidden_external = not vis
	_sync_ui_visibility()


func _sync_ui_visibility() -> void:
	var allow_hud := (not _in_battle_hidden) and (not _hud_hidden_external)
	if tracker_panel != null:
		tracker_panel.visible = allow_hud and (not is_dialogue_open) and (not is_journal_open)
	if toast_panel != null and not allow_hud:
		toast_panel.visible = false
	# Hide overhead 3D nameplates while conversing so close-up dialogue shots stay crisp and unobstructed
	for entry in active_npc_entries:
		var nl: Label3D = entry.get("name_label")
		if nl != null:
			nl.visible = not is_dialogue_open
		var ind: Label3D = entry.get("indicator_label")
		if ind != null:
			ind.visible = (not is_dialogue_open) and (ind.text != "")


# ------------------------------------------------------------------ Process & Proximity Arbitration
func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer <= 0.0 and toast_panel != null:
			toast_panel.visible = false

	# Gentle idle breathing / talking animation for spawned NPCs
	for entry in active_npc_entries:
		entry["anim_t"] = float(entry["anim_t"]) + delta
		var mat: ShaderMaterial = entry["mat"]
		if mat == null:
			continue
		var talking: bool = is_dialogue_open and active_dialogue_npc_id == str(entry["npc_id"])
		var row_use: int = int(entry["base_row"])
		var col_use: int = 0
		if talking:
			col_use = 2 + (int(float(entry["anim_t"]) * 3.0) % 2)
			if player != null:
				var npc_n: Node3D = entry["node"]
				var diff := Vector2(player.position.x - npc_n.position.x, player.position.z - npc_n.position.z)
				row_use = WorldRouter._facing_vec_to_row(diff)
		else:
			col_use = int(float(entry["anim_t"]) * 1.35) % 2
		if bool((entry["data"] as Dictionary).get("static_frame", false)):
			col_use = 0 # 用走路表的 NPC（黑风寨探子）没有站立动画，停在第一帧
		mat.set_shader_parameter("frame_coords", Vector2(float(col_use), float(row_use)))
		var ind: Label3D = entry["indicator_label"]
		if ind != null and ind.visible:
			ind.position.y = 1.68 + sin(float(entry["anim_t"]) * 3.2) * 0.035

	if _in_battle_hidden or player == null or world_router == null:
		return
	if is_dialogue_open or is_journal_open or world_router.is_transition_busy():
		_clear_managed_prompt()
		return
	# Respect PlayerController's own sit/channel/slash/seat/dummy prompts!
	if player.has_native_prompt():
		_managing_prompt = false
		_last_prompt_text = ""
		return

	var target := get_nearest_interactable()
	if not target.is_empty():
		var prompt_text := "[E] " + str(target["prompt"])
		if not _managing_prompt or _last_prompt_text != prompt_text:
			_managing_prompt = true
			_last_prompt_text = prompt_text
			if hud != null:
				hud.set_interact_prompt(true, prompt_text)
	else:
		_clear_managed_prompt()


func _clear_managed_prompt() -> void:
	if _managing_prompt:
		_managing_prompt = false
		_last_prompt_text = ""
		if hud != null and (player == null or not player.has_native_prompt()):
			hud.set_interact_prompt(false)


## 对话范围内最近的 NPC；数据写 "interact_first": true 的压过旁边的出口和地标
func _get_nearest_npc() -> Dictionary:
	if player == null or world_router == null:
		return {}
	var ppos := player.position
	var on_upper := world_router.current_region_id == "T01_watertown_proto" \
		and ppos.x >= 1.40 and ppos.z <= 1.25 and ppos.y >= PlayerController.UPPER_LAYER_Y_THRESHOLD

	var best: Dictionary = {}
	var best_d := 999.0

	for entry in active_npc_entries:
		var nd: Dictionary = entry["data"]
		var req_upper := bool(nd.get("require_upper", false))
		if world_router.current_region_id == "T01_watertown_proto" and req_upper != on_upper:
			continue
		var npc_node: Node3D = entry["node"]
		var rad := float(nd.get("interact_radius", 1.25))
		var d := Vector2(ppos.x - npc_node.position.x, ppos.z - npc_node.position.z).length()
		if d <= rad and d < best_d:
			best_d = d
			best = {
				"type": "npc",
				"id": str(entry["npc_id"]),
				"prompt": "与 %s 对话（%s）" % [str(nd.get("name", "")), str(nd.get("title", ""))],
				"data": nd,
				"distance": best_d,
			}
	return best


func get_nearest_interactable() -> Dictionary:
	if player == null or world_router == null:
		return {}
	var ppos := player.position

	# 1. Active Region NPCs
	var best := _get_nearest_npc()
	if not best.is_empty() and bool((best["data"] as Dictionary).get("interact_first", false)):
		return best
	var best_d := float(best.get("distance", 999.0))

	# 2. Active Region Portals
	var portal := world_router.get_nearby_portal(ppos)
	if not portal.is_empty():
		var tp: Array = portal.get("trigger_pos", [0, 0, 0])
		var dp := Vector2(ppos.x - float(tp[0]), ppos.z - float(tp[2])).length()
		if dp < best_d:
			best_d = dp
			best = {
				"type": "portal",
				"id": str(portal.get("portal_id", "")),
				"prompt": str(portal.get("interact_prompt", "前往")),
				"data": portal,
			}

	# 2b. 区域地标交互点（洛阳的武馆 / 书院 / 布告栏 / 客栈）
	var rpt := world_router.get_nearby_region_point(ppos)
	if not rpt.is_empty():
		var rp: Vector3 = rpt["pos"]
		var dr := Vector2(ppos.x - rp.x, ppos.z - rp.z).length()
		if dr < best_d:
			best_d = dr
			best = {
				"type": "region_point",
				"id": str(rpt["id"]),
				"prompt": str(rpt["prompt"]),
				"data": rpt,
			}

	# 3. Active Region Encounters
	var enc := world_router.get_nearby_encounter(ppos)
	if not enc.is_empty():
		var ep: Array = enc.get("pos", [0, 0, 0])
		var de := Vector2(ppos.x - float(ep[0]), ppos.z - float(ep[2])).length()
		if de < best_d:
			best_d = de
			best = {
				"type": "encounter",
				"id": str(enc.get("encounter_id", "")),
				"prompt": str(enc.get("interact_prompt", "迎战")),
				"data": enc,
			}

	return best


func try_interact_nearby(immediate_travel: bool = false) -> bool:
	if _in_battle_hidden or world_router == null or world_router.is_transition_busy():
		return false
	if is_dialogue_open:
		advance_dialogue()
		return true
	if is_journal_open:
		return false
	if player != null and player.has_native_prompt():
		return false

	var target := get_nearest_interactable()
	if target.is_empty():
		return false
	match str(target["type"]):
		"npc":
			return open_dialogue_for_npc(str(target["id"]))
		"portal":
			_clear_managed_prompt()
			return world_router.interact_portal(target["data"] as Dictionary, immediate_travel)
		"encounter":
			_clear_managed_prompt()
			return world_router.trigger_encounter(str(target["id"]))
		"region_point":
			return world_router.interact_region_point(str(target["id"]))
	return false


func _unhandled_input(event: InputEvent) -> void:
	if handle_input(event):
		get_viewport().set_input_as_handled()


func handle_input(event: InputEvent) -> bool:
	if _in_battle_hidden:
		return false
	if not (event is InputEventKey):
		return false
	var kev := event as InputEventKey
	if not kev.pressed or kev.echo:
		return false
	# 统一使用 physical_keycode（与 player_controller.gd / project.godot 保持一致，非 QWERTY / 输入法布局行为一致）
	var key := kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
	var is_interact := kev.is_action("interact") or key == KEY_E

	# 1. Dialogue modal consumes 1-9, E, Space, Enter, Esc
	if is_dialogue_open:
		if is_interact or key == KEY_SPACE or key == KEY_ENTER or key == KEY_KP_ENTER:
			advance_dialogue()
			return true
		match key:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				select_choice(int(key) - int(KEY_1)) # 超出选项数时自己会忽略
				return true
			KEY_ESCAPE:
				close_dialogue()
				return true
		return true # Block world hotkeys while conversing

	# 2. O toggles Quest Journal panel cleanly (J remains reserved for attack_skill sword slash!)
	if key == KEY_O:
		toggle_journal()
		return true

	# 3. Esc closes Quest Journal
	if is_journal_open:
		if key == KEY_ESCAPE:
			set_journal_visible(false)
			return true
		return false

	# 4. E key arbitration (yields to PlayerController when sitting or near seats/dummy!)
	if is_interact:
		if player != null and (player.state == PlayerController.State.SIT or player.has_native_prompt()):
			return false
		if try_interact_nearby(false):
			return true

	return false


# ------------------------------------------------------------------ Dialogue Engine
func resolve_dialogue_id_for_npc(npc_id: String) -> String:
	if not npcs_by_id.has(npc_id):
		return ""
	var nd: Dictionary = npcs_by_id[npc_id]
	for route in nd.get("dialogue_routes", []):
		var rd: Dictionary = route
		var provider := str(rd.get("provider", ""))
		if provider != "":
			var cb: Callable = route_providers.get(provider, Callable())
			if cb.is_valid():
				var pid := str(cb.call(npc_id))
				if pid != "" and dialogues_by_id.has(pid):
					return pid
			if str(rd.get("dialogue_id", "")) == "":
				continue
			return str(rd.get("dialogue_id", ""))
		if bool(rd.get("default", false)):
			return str(rd.get("dialogue_id", ""))
		var wq := str(rd.get("when_quest", ""))
		var want_status := str(rd.get("status", ""))
		if wq != "" and get_quest_status_name(wq) == want_status:
			return str(rd.get("dialogue_id", ""))
	return ""


func open_dialogue_for_npc(npc_id: String) -> bool:
	var did := resolve_dialogue_id_for_npc(npc_id)
	if did == "" or not dialogues_by_id.has(did):
		return false
	return open_dialogue(npc_id, did)


func open_dialogue(npc_id: String, dialogue_id: String) -> bool:
	if not dialogues_by_id.has(dialogue_id):
		return false
	if is_journal_open:
		set_journal_visible(false)
	_clear_managed_prompt()

	_pending_redirect_dialogue = ""
	is_dialogue_open = true
	active_dialogue_npc_id = npc_id
	active_dialogue_id = dialogue_id
	var dlg: Dictionary = dialogues_by_id[dialogue_id]
	active_dialogue_node_id = str(dlg.get("start_node", "n1"))

	if player != null:
		player.controls_locked = true
		# Face player toward NPC cleanly
		for entry in active_npc_entries:
			if str(entry["npc_id"]) == npc_id:
				var npc_n: Node3D = entry["node"]
				var diff := Vector2(npc_n.position.x - player.position.x, npc_n.position.z - player.position.z)
				player.facing_row = WorldRouter._facing_vec_to_row(diff)
				player._apply_frame()
				break

	_render_current_dialogue_node()
	_sync_ui_visibility()
	dialogue_opened.emit(npc_id, dialogue_id)
	return true


func _render_current_dialogue_node() -> void:
	if not is_dialogue_open or not dialogues_by_id.has(active_dialogue_id):
		return
	var dlg: Dictionary = dialogues_by_id[active_dialogue_id]
	var nodes: Dictionary = dlg.get("nodes", {})
	if not nodes.has(active_dialogue_node_id):
		close_dialogue()
		return

	var node: Dictionary = nodes[active_dialogue_node_id]
	var speaker_id := str(dlg.get("speaker_id", active_dialogue_npc_id))
	var spk: Dictionary = npcs_by_id.get(speaker_id, {})

	dlg_speaker_lbl.text = str(spk.get("name", speaker_id))
	dlg_title_lbl.text = str(spk.get("title", ""))
	dlg_body_lbl.text = str(node.get("text", ""))

	# 优先加载 npc_sprite_catalog.json 登记的正式 64x64 像素头像（匹配 dialogue_npc_id 或 id），无匹配/缺失时回退原精灵裁切
	dlg_portrait_rect.texture = resolve_portrait_texture(speaker_id, spk)
	var portrait_frame := dlg_portrait_rect.get_parent() as Control
	if portrait_frame != null:
		portrait_frame.visible = dlg_portrait_rect.texture != null # 设施 / 擂台对手没有头像时整框隐藏

	# Rebuild branch choice buttons
	for c in dlg_choices_box.get_children():
		c.queue_free()
	active_dialogue_choices.clear()

	var choices: Array = node.get("choices", [])
	if choices.is_empty():
		dlg_choices_box.visible = false
		dlg_continue_lbl.visible = true
	else:
		dlg_choices_box.visible = true
		dlg_continue_lbl.visible = false
		for i in range(choices.size()):
			var cd: Dictionary = choices[i]
			active_dialogue_choices.append(cd)
			var btn := _make_choice_btn("[%d] %s" % [i + 1, str(cd.get("label", ""))])
			var idx := i
			btn.pressed.connect(func(): select_choice(idx))
			dlg_choices_box.add_child(btn)

	dialogue_panel.visible = true


var _last_action_fail_reason: String = ""
var _action_text_vars: Dictionary = {}


func _resolve_fail_next(entry: Dictionary) -> String:
	if _last_action_fail_reason == "daily_limit" and entry.has("daily_limit_next"):
		return str(entry.get("daily_limit_next", ""))
	if entry.has("fail_next"):
		return str(entry.get("fail_next", entry.get("next", "")))
	return str(entry.get("next", ""))


func select_choice(choice_idx: int) -> bool:
	if not is_dialogue_open or choice_idx < 0 or choice_idx >= active_dialogue_choices.size():
		return false
	var cd: Dictionary = active_dialogue_choices[choice_idx]
	var act_ok := true
	_last_action_fail_reason = ""
	if cd.has("action"):
		var act_v: Variant = cd["action"]
		if act_v is Dictionary or (act_v is String and str(act_v) != ""):
			act_ok = _execute_dialogue_action(act_v)
			if _consume_redirect():
				return true
	var next_id := _resolve_fail_next(cd) if not act_ok else str(cd.get("next", ""))
	if next_id == "":
		close_dialogue()
	else:
		active_dialogue_node_id = next_id
		_render_current_dialogue_node()
	return true


func advance_dialogue() -> void:
	if not is_dialogue_open:
		return
	if not active_dialogue_choices.is_empty():
		select_choice(0)
		return
	var dlg: Dictionary = dialogues_by_id.get(active_dialogue_id, {})
	var nodes: Dictionary = dlg.get("nodes", {})
	var node: Dictionary = nodes.get(active_dialogue_node_id, {})
	var act_ok := true
	_last_action_fail_reason = ""
	if node.has("action"):
		var act_v: Variant = node["action"]
		if act_v is Dictionary or (act_v is String and str(act_v) != ""):
			act_ok = _execute_dialogue_action(act_v)
			if _consume_redirect():
				return
	var next_id := _resolve_fail_next(node) if not act_ok else str(node.get("next", ""))
	if next_id == "":
		close_dialogue()
	else:
		active_dialogue_node_id = next_id
		_render_current_dialogue_node()


func get_portrait_filename_for_npc(npc_id: String) -> String:
	return str(npc_portrait_by_id.get(npc_id, ""))


func resolve_portrait_texture(speaker_id: String, spk: Dictionary) -> Texture2D:
	active_portrait_file = ""
	var candidates: Array[String] = []
	if speaker_id != "":
		candidates.append(speaker_id)
	if active_dialogue_npc_id != "" and active_dialogue_npc_id != speaker_id:
		candidates.append(active_dialogue_npc_id)
	for cand in candidates:
		var port_file := get_portrait_filename_for_npc(cand)
		if port_file != "":
			var port_tex := TextureLoader.load_tex(port_file)
			if port_tex != null:
				active_portrait_file = port_file
				return port_tex
	# 优雅回退：目录无匹配或正式头像缺失时，裁切精灵表正面头像区
	var sheet_file := str(spk.get("sprite_sheet", ""))
	if sheet_file == "":
		return null # 设施 / 擂台对手这类没有精灵的说话人：不显示头像
	var sheet_tex := TextureLoader.load_tex(sheet_file)
	if sheet_tex != null:
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet_tex
		atlas.region = Rect2(8, 12, 48, 48)
		return atlas
	return null


func close_dialogue() -> void:
	_pending_redirect_dialogue = ""
	if not is_dialogue_open:
		return
	var closed_npc := active_dialogue_npc_id
	is_dialogue_open = false
	active_dialogue_npc_id = ""
	active_dialogue_id = ""
	active_dialogue_node_id = ""
	active_dialogue_choices.clear()
	active_portrait_file = ""
	if dialogue_panel != null:
		dialogue_panel.visible = false
	if player != null and not _in_battle_hidden and (world_router == null or not world_router.is_transition_busy()):
		player.controls_locked = false
	_sync_ui_visibility()
	dialogue_closed.emit(closed_npc)


## 给演出等外部系统用：执行一条对话动作（写法同 dialogues.json 的 action）
func run_action(action_val: Variant) -> bool:
	return _execute_dialogue_action(action_val)


func _execute_dialogue_action(action_val: Variant) -> bool:
	if action_val is Dictionary:
		return _execute_data_driven_action(action_val as Dictionary)
	var action_str := str(action_val)
	for prefix in action_handlers.keys():
		if action_str.begins_with(str(prefix)):
			var cb: Callable = action_handlers[prefix]
			if cb.is_valid():
				cb.call(action_str)
			return true
	if action_str.begins_with("accept_quest:"):
		var qid := action_str.substr("accept_quest:".length())
		accept_quest(qid)
	elif action_str.begins_with("ensure_quest:"):
		var qid := action_str.substr("ensure_quest:".length())
		if get_quest_status(qid) == QuestStatus.NOT_STARTED:
			accept_quest(qid)
	elif action_str.begins_with("complete_quest:"):
		var qid := action_str.substr("complete_quest:".length())
		complete_quest(qid)
	elif action_str == "guide_dummy":
		show_toast("院中木桩已标明：靠近按 E 即可演武热身。")
		guide_dummy_requested.emit()
	elif action_str == "mark_world_sects":
		world_sects_marked = true
		if quests_by_id.has("q_sect_waypoints") and get_quest_status("q_sect_waypoints") != QuestStatus.COMPLETED:
			accept_quest("q_sect_waypoints", false)
			complete_quest("q_sect_waypoints", false)
		show_toast("已在江湖堪舆标出：洛阳城（中原）与 武当山（荆襄）")
		_refresh_tracker_ui()
		_refresh_journal_ui()
		_refresh_npc_indicators()
	return true


## 通用数据驱动对话动作处理器（消耗/奖励/回精/推时辰/首领 flag/按日限次/切入遭遇），零区域硬编码
func _execute_data_driven_action(act: Dictionary) -> bool:
	_last_action_fail_reason = ""
	_action_text_vars.clear()
	if act.has("trigger_encounter"):
		var tmsg := str(act.get("toast", ""))
		if tmsg != "":
			show_toast(tmsg)
		encounter_requested.emit(str(act["trigger_encounter"]))
		return true

	var gs := get_game_state()
	if gs == null:
		_last_action_fail_reason = "no_state"
		return false

	# 1. 一次性领取守卫
	var once_flag := str(act.get("once_flag", ""))
	if once_flag != "" and bool(gs.get_flag(once_flag, false)):
		_last_action_fail_reason = "already_claimed"
		var claimed_msg := str(act.get("already_claimed_text", ""))
		if claimed_msg != "":
			show_toast(claimed_msg)
		return false

	# 2. 按江湖年历日期的每日限次守卫
	var daily_key := str(act.get("daily_key", ""))
	var daily_limit := int(act.get("daily_limit", 0))
	if daily_key != "" and daily_limit > 0 and gs.get_daily_usage_count(daily_key) >= daily_limit:
		_last_action_fail_reason = "daily_limit"
		show_toast(str(act.get("daily_limit_text", act.get("insufficient_text", "今日次数已达上限。"))))
		return false

	# 2b. 传功授招：已会的不再收费，学识不够不教
	var learn_id := str(act.get("learn", ""))
	if learn_id != "":
		if martial_system == null:
			_last_action_fail_reason = "no_state"
			return false
		if martial_system.is_learned(learn_id):
			_last_action_fail_reason = "already_claimed"
			show_toast("「%s」你已经会了。" % martial_system.display_name_of(learn_id))
			return false
		if gs.knowledge_level < int(act.get("require_knowledge", 0)):
			_last_action_fail_reason = "insufficient"
			show_toast("学识不够，要到 Lv.%d 才听得懂。" % int(act["require_knowledge"]))
			return false

	# 3. 原子化校验全部消耗（银两 / 精力 / 武学点）
	var cost: Dictionary = act.get("cost", {})
	var cost_silver := int(cost.get("silver", 0))
	var cost_stamina := int(cost.get("stamina", 0))
	var cost_mp := int(cost.get("martial_points", 0))
	if (cost_silver > 0 and gs.silver < cost_silver) \
		or (cost_stamina > 0 and gs.stamina < cost_stamina) \
		or (cost_mp > 0 and gs.martial_points < cost_mp):
		_last_action_fail_reason = "insufficient"
		show_toast(str(act.get("insufficient_text", "资源不足，无法执行。")))
		return false

	# 4. 扣除消耗
	if cost_silver > 0:
		gs.spend_silver(cost_silver)
	if cost_stamina > 0:
		gs.modify_stamina(-cost_stamina)
	if cost_mp > 0:
		gs.spend_martial_points(cost_mp)

	if learn_id != "":
		martial_system.learn(learn_id)

	# 5. 回复精力（"full" 回满或整数增量）
	if act.has("restore_stamina"):
		var rs: Variant = act["restore_stamina"]
		if rs is String and str(rs) == "full":
			gs.modify_stamina(gs.max_stamina)
		else:
			gs.modify_stamina(int(rs))

	# 6. 发放奖励（经 /root/GameState.grant_rewards / add_knowledge_level / advance_knowledge_progressive）
	var grant: Dictionary = act.get("grant", {})
	var source := str(act.get("reward_source", "dialogue_action"))
	var used_overflow := false
	var used_progress := false
	var kn_gain := int(grant.get("knowledge", 0))
	if kn_gain > 0:
		var prog_key := str(act.get("progress_key", ""))
		var prog_formula := str(act.get("progress_formula", ""))
		if prog_key != "" and prog_formula == "level_plus_one":
			var pres := gs.advance_knowledge_progressive(prog_key, kn_gain, 10)
			_action_text_vars["progress"] = str(pres.get("progress", 0))
			_action_text_vars["progress_required"] = str(pres.get("required", 0))
			if bool(pres.get("at_max", false)):
				if act.has("overflow_grant"):
					used_overflow = true
					var ov: Dictionary = act["overflow_grant"]
					gs.grant_rewards(
						int(ov.get("martial_points", 0)),
						int(ov.get("silver", 0)),
						int(ov.get("morality", 0)),
						source,
						str(ov.get("item", ""))
					)
			elif not bool(pres.get("leveled_up", false)):
				used_progress = true
		elif gs.knowledge_level < 10:
			gs.add_knowledge_level(kn_gain)
		elif act.has("overflow_grant"):
			used_overflow = true
			var ov: Dictionary = act["overflow_grant"]
			gs.grant_rewards(
				int(ov.get("martial_points", 0)),
				int(ov.get("silver", 0)),
				int(ov.get("morality", 0)),
				source,
				str(ov.get("item", ""))
			)
	var mp_gain := int(grant.get("martial_points", 0))
	var ag_gain := int(grant.get("silver", 0))
	var mor_gain := int(grant.get("morality", 0))
	var item_gain := str(grant.get("item", ""))
	if mp_gain != 0 or ag_gain != 0 or mor_gain != 0 or item_gain != "":
		gs.grant_rewards(mp_gain, ag_gain, mor_gain, source, item_gain)

	# 7. 在推时辰前先记录当日次数与 flag（避免跨子时误算到次日）
	if once_flag != "":
		gs.set_flag(once_flag, true)
	if daily_key != "":
		gs.record_daily_usage(daily_key, 1)
	var inc_flag := str(act.get("inc_flag", ""))
	if inc_flag != "":
		gs.set_flag(inc_flag, int(gs.get_flag(inc_flag, 0)) + 1)

	# 8. 推进江湖年历时辰
	var adv_sh := int(act.get("advance_shichen", 0))
	if adv_sh > 0:
		gs.advance_shichen(adv_sh)

	# 9. 格式化并显示提示
	var msg_tpl := ""
	if used_overflow:
		msg_tpl = str(act.get("overflow_text", ""))
	elif used_progress:
		msg_tpl = str(act.get("progress_text", act.get("success_text", "")))
	else:
		msg_tpl = str(act.get("success_text", act.get("toast", "")))
	if msg_tpl != "":
		show_toast(_format_action_text(msg_tpl, gs))
	return true


func _format_action_text(tpl: String, gs: GameStateStore) -> String:
	return tpl \
		.replace("{stamina}", str(gs.stamina)) \
		.replace("{max_stamina}", str(gs.max_stamina)) \
		.replace("{silver}", str(gs.silver)) \
		.replace("{martial_points}", str(gs.martial_points)) \
		.replace("{knowledge}", str(gs.knowledge_level)) \
		.replace("{progress}", str(_action_text_vars.get("progress", 0))) \
		.replace("{progress_required}", str(_action_text_vars.get("progress_required", 0))) \
		.replace("{calendar}", gs.get_calendar_text())


# ------------------------------------------------------------------ Quest State Machine
func get_quest_status(quest_id: String) -> int:
	if not quest_states.has(quest_id):
		return QuestStatus.NOT_STARTED
	return int((quest_states[quest_id] as Dictionary)["status"])


func get_quest_status_name(quest_id: String) -> String:
	return QuestStatus.keys()[get_quest_status(quest_id)]


func get_quest_step_index(quest_id: String) -> int:
	if not quest_states.has(quest_id):
		return 0
	return int((quest_states[quest_id] as Dictionary)["step_index"])


## 进行中的任务现在停在哪一步；没在进行返回空串
func get_active_step_id(quest_id: String) -> String:
	if get_quest_status(quest_id) != QuestStatus.ACTIVE:
		return ""
	return str((quests_by_id[quest_id]["steps"][get_quest_step_index(quest_id)] as Dictionary).get("step_id", ""))


## 剧情脚本推进任务：只有正好停在 step_id 这一步才往下走
func advance_quest(quest_id: String, step_id: String) -> bool:
	if step_id == "" or get_active_step_id(quest_id) != step_id:
		return false
	_advance_quest_step(quest_id, step_id)
	_refresh_tracker_ui()
	_refresh_journal_ui()
	_refresh_npc_indicators()
	return true


func accept_quest(quest_id: String, announce: bool = true) -> bool:
	if not quests_by_id.has(quest_id):
		return false
	var st: Dictionary = quest_states[quest_id]
	if int(st["status"]) != QuestStatus.NOT_STARTED:
		return false
	st["status"] = QuestStatus.ACTIVE
	st["step_index"] = 0
	st["completed_steps"] = [] as Array[String]
	selected_quest_id = quest_id
	var gs := get_game_state()
	if gs != null and _quest_locks_origin(quest_id):
		gs.mark_quest_progressed(quest_id)

	# Immediately check if player is already inside target region or already cleared the encounter!
	var qd: Dictionary = quests_by_id[quest_id]
	var steps: Array = qd.get("steps", [])
	if world_router != null and steps.size() > 0:
		var s0: Dictionary = steps[0]
		if str(s0.get("trigger_type", "")) == "enter_region" and world_router.current_region_id == str(s0.get("trigger_target", "")):
			_advance_quest_step(quest_id, str(s0.get("step_id", "")))
	if world_router != null:
		for eid in world_router.cleared_encounters.keys():
			if bool(world_router.cleared_encounters[eid]):
				on_encounter_victory(str(eid))

	if announce:
		show_toast("接取任务：%s" % str(qd.get("title", quest_id)))
	_refresh_tracker_ui()
	_refresh_journal_ui()
	_refresh_npc_indicators()
	quest_accepted.emit(quest_id)
	return true


func on_region_changed(region_id: String, _spawn_id: String) -> void:
	if is_dialogue_open:
		close_dialogue()
	_clear_managed_prompt()
	_respawn_npcs_for_region(region_id)

	# Auto-advance any active quest step waiting on enter_region
	for qid in quest_order:
		var st: Dictionary = quest_states[qid]
		if int(st["status"]) != QuestStatus.ACTIVE:
			continue
		var qd: Dictionary = quests_by_id[qid]
		var steps: Array = qd.get("steps", [])
		var idx := int(st["step_index"])
		if idx < steps.size():
			var step: Dictionary = steps[idx]
			if str(step.get("trigger_type", "")) == "enter_region" and str(step.get("trigger_target", "")) == region_id:
				_advance_quest_step(qid, str(step.get("step_id", "")))
				show_toast("任务进度更新：已抵达黑风官道，清剿劫镖路障！")
	_refresh_tracker_ui()
	_refresh_journal_ui()
	_refresh_npc_indicators()


func on_encounter_victory(encounter_id: String) -> void:
	if world_router != null:
		world_router.mark_encounter_cleared(encounter_id)

	# If player defeated bandits before talking to Zhou or Zhao, auto-accept bounty so loop never deadlocks!
	if encounter_id == "enc_bandit_heifeng_squad" and get_quest_status("q_bounty_heifeng_road") == QuestStatus.NOT_STARTED:
		accept_quest("q_bounty_heifeng_road", false)

	for qid in quest_order:
		var st: Dictionary = quest_states[qid]
		if int(st["status"]) != QuestStatus.ACTIVE:
			continue
		var qd: Dictionary = quests_by_id[qid]
		var steps: Array = qd.get("steps", [])
		for i in range(steps.size()):
			var step: Dictionary = steps[i]
			if str(step.get("trigger_type", "")) == "encounter_victory" and str(step.get("trigger_target", "")) == encounter_id:
				# Mark any earlier travel step done too
				for prev_i in range(i + 1):
					var psid := str((steps[prev_i] as Dictionary).get("step_id", ""))
					if not (st["completed_steps"] as Array).has(psid):
						(st["completed_steps"] as Array).append(psid)
				st["step_index"] = mini(i + 1, steps.size() - 1)
				if i + 1 >= steps.size() - 1:
					st["status"] = QuestStatus.READY_TURNIN
				show_toast("劫镖恶徒已退散！请向赵镖头复命交付悬赏。")
				quest_updated.emit(qid, int(st["step_index"]))
				break

	_refresh_tracker_ui()
	_refresh_journal_ui()
	_refresh_npc_indicators()


func _advance_quest_step(quest_id: String, step_id: String) -> void:
	if not quest_states.has(quest_id):
		return
	var st: Dictionary = quest_states[quest_id]
	var qd: Dictionary = quests_by_id[quest_id]
	var steps: Array = qd.get("steps", [])
	if not (st["completed_steps"] as Array).has(step_id):
		(st["completed_steps"] as Array).append(step_id)
	var next_idx := mini(int(st["step_index"]) + 1, max(0, steps.size() - 1))
	st["step_index"] = next_idx
	if next_idx == steps.size() - 1 and str((steps[next_idx] as Dictionary).get("trigger_type", "")) == "complete_action":
		# Keep ACTIVE until encounter_victory or if previous step was encounter_victory
		pass
	quest_updated.emit(quest_id, next_idx)


func complete_quest(quest_id: String, announce: bool = true) -> bool:
	if not quests_by_id.has(quest_id) or not quest_states.has(quest_id):
		return false
	var st: Dictionary = quest_states[quest_id]
	if int(st["status"]) == QuestStatus.COMPLETED:
		return false
	var qd: Dictionary = quests_by_id[quest_id]
	var steps: Array = qd.get("steps", [])
	for s in steps:
		var sid := str((s as Dictionary).get("step_id", ""))
		if not (st["completed_steps"] as Array).has(sid):
			(st["completed_steps"] as Array).append(sid)
	st["step_index"] = max(0, steps.size() - 1)
	st["status"] = QuestStatus.COMPLETED

	var rew: Dictionary = qd.get("rewards", {})
	var mp_gain := int(rew.get("martial_points", 0))
	var ag_gain := int(rew.get("silver", 0))
	var mor_gain := int(rew.get("morality_delta", 0))
	var item_name := str(rew.get("item", ""))
	var gs := get_game_state()
	if gs != null:
		gs.grant_rewards(mp_gain, ag_gain, mor_gain, "quest:" + quest_id, item_name)
		gs.mark_quest_progressed(quest_id)

	if announce:
		show_toast("完成 %s！武学点+%d · 银两+%d · 善恶%+d" % [
			str(qd.get("title", quest_id)),
			mp_gain,
			ag_gain,
			mor_gain,
		])

	_refresh_tracker_ui()
	_refresh_journal_ui()
	_refresh_npc_indicators()
	quest_completed.emit(quest_id, rew)
	return true


func _on_portal_blocked(_portal_id: String, msg: String) -> void:
	show_toast(msg)


func show_toast(msg: String, duration: float = 2.8) -> void:
	if toast_panel == null or toast_lbl == null:
		return
	toast_lbl.text = msg
	toast_panel.visible = (not _in_battle_hidden) and (not _hud_hidden_external)
	_toast_timer = duration


# ------------------------------------------------------------------ Journal Panel Controls
func toggle_journal() -> void:
	set_journal_visible(not is_journal_open)


func set_journal_visible(vis: bool) -> void:
	if vis and is_dialogue_open:
		close_dialogue()
	is_journal_open = vis
	if journal_overlay != null:
		journal_overlay.visible = vis
	if player != null and not _in_battle_hidden and (world_router == null or not world_router.is_transition_busy()):
		player.controls_locked = vis
	if vis:
		_clear_managed_prompt()
		_refresh_journal_ui()
	_sync_ui_visibility()


func set_journal_tab(tab_idx: int) -> void:
	journal_tab_index = clampi(tab_idx, 0, 1)
	_refresh_journal_ui()


# ------------------------------------------------------------------ Xuan-Paper Ink-Gold UI Construction
func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "DialogueQuestUI"
	ui_layer.layer = 20
	add_child(ui_layer)

	ui_root = Control.new()
	ui_root.name = "UIRoot"
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Explicit Simplified Chinese SystemFont (avoid macOS PingFang.ttc TC/HK index-0 missing simplified glyphs like '远'; includes Linux Noto fallback)
	var cjk_font := SystemFont.new()
	cjk_font.font_names = PackedStringArray(CuihuHUD.CJK_FONT_NAMES)
	var ui_theme := Theme.new()
	ui_theme.default_font = cjk_font
	ui_root.theme = ui_theme
	ui_layer.add_child(ui_root)

	_build_tracker_card()
	_build_toast_banner()
	_build_dialogue_panel()
	_build_journal_panel()


## 右上角图标栏下面的当前任务：没有底框，字右对齐，点一下打开任务（#47）
func _build_tracker_card() -> void:
	tracker_panel = PanelContainer.new()
	tracker_panel.name = "QuestTrackerCard"
	tracker_panel.anchor_left = 1.0
	tracker_panel.anchor_right = 1.0
	tracker_panel.offset_left = -330
	tracker_panel.offset_right = -28
	tracker_panel.offset_top = 134
	tracker_panel.offset_bottom = 204
	tracker_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	# 字后面垫一层从右往左淡出的墨影，压在亮背景上也看得清
	var shade := Gradient.new()
	shade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	shade.colors = PackedColorArray([Color(0.05, 0.06, 0.06, 0.0), Color(0.05, 0.06, 0.06, 0.5), Color(0.05, 0.06, 0.06, 0.6)])
	var shade_tex := GradientTexture2D.new()
	shade_tex.gradient = shade
	var st := StyleBoxTexture.new()
	st.texture = shade_tex
	st.expand_margin_left = 50
	st.expand_margin_right = 28
	st.expand_margin_top = 3
	st.expand_margin_bottom = 5
	tracker_panel.add_theme_stylebox_override("panel", st)
	tracker_panel.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			toggle_journal()
	)
	ui_root.add_child(tracker_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tracker_panel.add_child(vb)
	tracker_title_lbl = InkUI.label(vb, "", Rect2(), 36, InkUI.BRIGHT_GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT, 9)
	tracker_step_lbl = InkUI.label(vb, "", Rect2(), 25, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_RIGHT, 8)
	tracker_step_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY


func _build_toast_banner() -> void:
	toast_panel = PanelContainer.new()
	toast_panel.name = "ToastBanner"
	toast_panel.anchor_left = 0.5
	toast_panel.anchor_right = 0.5
	toast_panel.offset_left = -260
	toast_panel.offset_right = 260
	toast_panel.offset_top = 150
	toast_panel.offset_bottom = 186
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.visible = false
	var st := _make_style(Color(0.11, 0.14, 0.14, 0.88), Color(0.86, 0.70, 0.36, 0.92), 1, 6)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	toast_panel.add_theme_stylebox_override("panel", st)
	ui_root.add_child(toast_panel)

	toast_lbl = Label.new()
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_font_size_override("font_size", 13)
	toast_lbl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.62))
	toast_panel.add_child(toast_lbl)


func _build_dialogue_panel() -> void:
	# Xuan-paper ink-gold scroll box cleanly above bottom hint bar (offset_bottom = -52)
	dialogue_panel = PanelContainer.new()
	dialogue_panel.name = "DialoguePanel"
	dialogue_panel.anchor_left = 0.5
	dialogue_panel.anchor_right = 0.5
	dialogue_panel.anchor_top = 1.0
	dialogue_panel.anchor_bottom = 1.0
	dialogue_panel.offset_left = -410
	dialogue_panel.offset_right = 410
	dialogue_panel.offset_top = -256
	dialogue_panel.offset_bottom = -50
	dialogue_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	dialogue_panel.visible = false

	# Outer ink-gold frame
	var outer_st := _make_style(Color(0.11, 0.14, 0.14, 0.95), Color(0.80, 0.66, 0.36, 0.95), 2, 6)
	outer_st.content_margin_left = 8
	outer_st.content_margin_right = 8
	outer_st.content_margin_top = 8
	outer_st.content_margin_bottom = 8
	dialogue_panel.add_theme_stylebox_override("panel", outer_st)
	dialogue_panel.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if active_dialogue_choices.is_empty():
				advance_dialogue()
	)
	ui_root.add_child(dialogue_panel)

	# Inner xuan-paper card
	var paper := PanelContainer.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper_st := _make_style(Color(0.94, 0.90, 0.81, 0.97), Color(0.64, 0.52, 0.30, 0.85), 1, 4)
	paper_st.content_margin_left = 14
	paper_st.content_margin_right = 14
	paper_st.content_margin_top = 10
	paper_st.content_margin_bottom = 10
	paper.add_theme_stylebox_override("panel", paper_st)
	dialogue_panel.add_child(paper)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(row)

	# Left column: crisp pixel portrait + speaker seal
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(108, 0)
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 6)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left_col)

	var portrait_frame := PanelContainer.new()
	portrait_frame.custom_minimum_size = Vector2(72, 72)
	portrait_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p_st := _make_style(Color(0.14, 0.18, 0.18, 0.94), Color(0.76, 0.62, 0.34, 0.90), 2, 4)
	p_st.content_margin_left = 2
	p_st.content_margin_right = 2
	p_st.content_margin_top = 2
	p_st.content_margin_bottom = 2
	portrait_frame.add_theme_stylebox_override("panel", p_st)
	left_col.add_child(portrait_frame)

	dlg_portrait_rect = TextureRect.new()
	dlg_portrait_rect.custom_minimum_size = Vector2(64, 64)
	dlg_portrait_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dlg_portrait_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dlg_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dlg_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dlg_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dlg_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_child(dlg_portrait_rect)

	var name_plaque := PanelContainer.new()
	name_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n_st := _make_style(Color(0.14, 0.18, 0.18, 0.95), Color(0.78, 0.62, 0.32, 0.85), 1, 3)
	n_st.content_margin_left = 6
	n_st.content_margin_right = 6
	n_st.content_margin_top = 3
	n_st.content_margin_bottom = 3
	name_plaque.add_theme_stylebox_override("panel", n_st)
	left_col.add_child(name_plaque)

	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 1)
	nv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_plaque.add_child(nv)

	dlg_speaker_lbl = Label.new()
	dlg_speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dlg_speaker_lbl.add_theme_font_size_override("font_size", 14)
	dlg_speaker_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	nv.add_child(dlg_speaker_lbl)

	dlg_title_lbl = Label.new()
	dlg_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dlg_title_lbl.add_theme_font_size_override("font_size", 10)
	dlg_title_lbl.add_theme_color_override("font_color", Color(0.76, 0.83, 0.80))
	nv.add_child(dlg_title_lbl)

	# Right column: body text + choices
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right_col)

	dlg_body_lbl = Label.new()
	dlg_body_lbl.custom_minimum_size = Vector2(0, 56)
	dlg_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_body_lbl.add_theme_font_size_override("font_size", 17)
	dlg_body_lbl.add_theme_color_override("font_color", Color(0.14, 0.11, 0.09))
	right_col.add_child(dlg_body_lbl)

	dlg_choices_box = VBoxContainer.new()
	dlg_choices_box.add_theme_constant_override("separation", 5)
	right_col.add_child(dlg_choices_box)

	dlg_continue_lbl = Label.new()
	dlg_continue_lbl.text = "点击或按 [E / Space] 继续 ▸"
	dlg_continue_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dlg_continue_lbl.add_theme_font_size_override("font_size", 12)
	dlg_continue_lbl.add_theme_color_override("font_color", Color(0.54, 0.34, 0.16))
	dlg_continue_lbl.visible = false
	right_col.add_child(dlg_continue_lbl)


func _build_journal_panel() -> void:
	journal_overlay = ColorRect.new()
	journal_overlay.name = "QuestJournalOverlay"
	journal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	journal_overlay.color = Color(0.03, 0.05, 0.05, 0.56)
	journal_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	journal_overlay.visible = false
	ui_root.add_child(journal_overlay)

	journal_panel = PanelContainer.new()
	journal_panel.name = "QuestJournalPanel"
	journal_panel.anchor_left = 0.5
	journal_panel.anchor_right = 0.5
	journal_panel.anchor_top = 0.5
	journal_panel.anchor_bottom = 0.5
	journal_panel.offset_left = -360
	journal_panel.offset_right = 360
	journal_panel.offset_top = -222
	journal_panel.offset_bottom = 222
	journal_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var frame_st := _make_style(Color(0.10, 0.14, 0.14, 0.96), Color(0.82, 0.68, 0.38, 0.95), 2, 6)
	frame_st.content_margin_left = 10
	frame_st.content_margin_right = 10
	frame_st.content_margin_top = 10
	frame_st.content_margin_bottom = 10
	journal_panel.add_theme_stylebox_override("panel", frame_st)
	journal_overlay.add_child(journal_panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	journal_panel.add_child(root_v)

	# Header bar with Tabs + Close button
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root_v.add_child(header)

	var title_lbl := Label.new()
	title_lbl.text = "江湖行卷 · 任务与堪舆"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 17)
	title_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	header.add_child(title_lbl)

	journal_tab_quests_btn = _make_tab_btn("悬赏任务")
	journal_tab_quests_btn.pressed.connect(func(): set_journal_tab(0))
	header.add_child(journal_tab_quests_btn)

	journal_tab_sects_btn = _make_tab_btn("门派堪舆")
	journal_tab_sects_btn.pressed.connect(func(): set_journal_tab(1))
	header.add_child(journal_tab_sects_btn)

	var close_btn := _make_tab_btn("关闭 [O]")
	close_btn.pressed.connect(func(): set_journal_visible(false))
	header.add_child(close_btn)

	# Inner xuan-paper body
	var body_paper := PanelContainer.new()
	body_paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bp_st := _make_style(Color(0.94, 0.90, 0.82, 0.98), Color(0.62, 0.50, 0.30, 0.85), 1, 4)
	bp_st.content_margin_left = 14
	bp_st.content_margin_right = 14
	bp_st.content_margin_top = 12
	bp_st.content_margin_bottom = 12
	body_paper.add_theme_stylebox_override("panel", bp_st)
	root_v.add_child(body_paper)

	# Tab 0: Split quest list & detail
	var q_split := HBoxContainer.new()
	q_split.name = "QuestsTabBody"
	q_split.add_theme_constant_override("separation", 14)
	body_paper.add_child(q_split)

	journal_quest_list_box = VBoxContainer.new()
	journal_quest_list_box.custom_minimum_size = Vector2(226, 0)
	journal_quest_list_box.add_theme_constant_override("separation", 6)
	q_split.add_child(journal_quest_list_box)

	var vsep := ColorRect.new()
	vsep.custom_minimum_size = Vector2(1, 0)
	vsep.color = Color(0.68, 0.58, 0.42, 0.65)
	q_split.add_child(vsep)

	journal_detail_box = VBoxContainer.new()
	journal_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	journal_detail_box.add_theme_constant_override("separation", 7)
	q_split.add_child(journal_detail_box)

	# Tab 1: Regions & Sects overview
	journal_sects_box = VBoxContainer.new()
	journal_sects_box.name = "SectsTabBody"
	journal_sects_box.add_theme_constant_override("separation", 8)
	journal_sects_box.visible = false
	body_paper.add_child(journal_sects_box)

	# Footer player progression strip
	journal_stats_lbl = Label.new()
	journal_stats_lbl.add_theme_font_size_override("font_size", 12)
	journal_stats_lbl.add_theme_color_override("font_color", Color(0.86, 0.89, 0.82))
	root_v.add_child(journal_stats_lbl)


func _refresh_tracker_ui() -> void:
	if tracker_title_lbl == null or tracker_step_lbl == null:
		return
	var tracked_id := ""
	# Prefer active or ready-to-turn-in bounty quest
	for qid in quest_order:
		var st := get_quest_status(qid)
		if st == QuestStatus.READY_TURNIN or st == QuestStatus.ACTIVE:
			tracked_id = qid
			break

	if tracked_id != "":
		var qd: Dictionary = quests_by_id[tracked_id]
		var st_dict: Dictionary = quest_states[tracked_id]
		var steps: Array = qd.get("steps", [])
		var sidx := clampi(int(st_dict["step_index"]), 0, max(0, steps.size() - 1))
		tracker_title_lbl.text = str(qd.get("title", tracked_id))
		if int(st_dict["status"]) == QuestStatus.READY_TURNIN:
			tracker_step_lbl.text = "可交付：" + str((steps[sidx] as Dictionary).get("text", ""))
		else:
			tracker_step_lbl.text = str((steps[sidx] as Dictionary).get("text", ""))
	elif get_quest_status("q_bounty_heifeng_road") == QuestStatus.COMPLETED:
		tracker_title_lbl.text = "[悬赏] 黑风官道已肃清 ✓"
		tracker_step_lbl.text = "银两 %d · 武学点 %d · 善恶 %+d" % [silver, martial_points, morality]
	else:
		tracker_title_lbl.text = "初入江湖 · 驿站寻访"
		tracker_step_lbl.text = "室内寻周铁拳接悬赏，阶前问清风使"


func _refresh_journal_ui() -> void:
	if journal_quest_list_box == null or journal_detail_box == null or journal_sects_box == null:
		return

	var q_body := journal_quest_list_box.get_parent() as Control
	q_body.visible = (journal_tab_index == 0)
	journal_sects_box.visible = (journal_tab_index == 1)

	journal_tab_quests_btn.add_theme_color_override("font_color", Color(0.98, 0.88, 0.50) if journal_tab_index == 0 else Color(0.80, 0.85, 0.82))
	journal_tab_sects_btn.add_theme_color_override("font_color", Color(0.98, 0.88, 0.50) if journal_tab_index == 1 else Color(0.80, 0.85, 0.82))

	# 1. Populate Quest List & Details
	for c in journal_quest_list_box.get_children():
		c.queue_free()
	for c in journal_detail_box.get_children():
		c.queue_free()

	for qid in quest_order:
		var qd: Dictionary = quests_by_id[qid]
		var st := get_quest_status(qid)
		if st == QuestStatus.NOT_STARTED and bool(qd.get("hidden_until_started", false)):
			continue
		var tag := "可接取"
		match st:
			QuestStatus.ACTIVE: tag = "进行中"
			QuestStatus.READY_TURNIN: tag = "可交付"
			QuestStatus.COMPLETED: tag = "已完成"
		var btn := _make_choice_btn("%s\n状态：%s" % [str(qd.get("title", qid)), tag])
		if qid == selected_quest_id:
			var sel_st := _make_style(Color(0.20, 0.25, 0.24, 0.96), Color(0.84, 0.68, 0.34, 0.96), 2, 4)
			sel_st.content_margin_left = 10
			sel_st.content_margin_right = 10
			sel_st.content_margin_top = 5
			sel_st.content_margin_bottom = 5
			btn.add_theme_stylebox_override("normal", sel_st)
			btn.add_theme_color_override("font_color", Color(0.98, 0.90, 0.58))
		var target_qid := qid
		btn.pressed.connect(func():
			selected_quest_id = target_qid
			_refresh_journal_ui()
		)
		journal_quest_list_box.add_child(btn)

	if quests_by_id.has(selected_quest_id):
		var qd: Dictionary = quests_by_id[selected_quest_id]
		var st_dict: Dictionary = quest_states[selected_quest_id]
		var st: int = int(st_dict["status"])
		var done_steps: Array = st_dict["completed_steps"]

		var q_title := Label.new()
		q_title.text = str(qd.get("title", selected_quest_id))
		q_title.add_theme_font_size_override("font_size", 17)
		q_title.add_theme_color_override("font_color", Color(0.16, 0.12, 0.09))
		journal_detail_box.add_child(q_title)

		var q_sum := Label.new()
		q_sum.text = str(qd.get("summary", ""))
		q_sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q_sum.add_theme_font_size_override("font_size", 13)
		q_sum.add_theme_color_override("font_color", Color(0.28, 0.23, 0.18))
		journal_detail_box.add_child(q_sum)

		var step_hdr := Label.new()
		step_hdr.text = "任务脉络："
		step_hdr.add_theme_font_size_override("font_size", 13)
		step_hdr.add_theme_color_override("font_color", Color(0.48, 0.22, 0.16))
		journal_detail_box.add_child(step_hdr)

		var steps: Array = qd.get("steps", [])
		for i in range(steps.size()):
			var s: Dictionary = steps[i]
			var sid := str(s.get("step_id", ""))
			var is_done := done_steps.has(sid)
			var is_cur := (st == QuestStatus.ACTIVE or st == QuestStatus.READY_TURNIN) and (i == int(st_dict["step_index"]))
			var mark := "✓ " if is_done else ("◆ " if is_cur else "○ ")
			var stext := str(s.get("done_text", s.get("text", ""))) if is_done else str(s.get("text", ""))
			var sl := Label.new()
			sl.text = mark + stext
			sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sl.add_theme_font_size_override("font_size", 13)
			sl.add_theme_color_override("font_color", Color(0.22, 0.44, 0.30) if is_done else (Color(0.52, 0.24, 0.14) if is_cur else Color(0.42, 0.38, 0.34)))
			journal_detail_box.add_child(sl)

		var rew: Dictionary = qd.get("rewards", {})
		var rew_lbl := Label.new()
		rew_lbl.text = "悬赏酬谢：武学点 +%d ｜ 银两 +%d ｜ 善恶 +%d ｜ 信物：%s" % [
			int(rew.get("martial_points", 0)),
			int(rew.get("silver", 0)),
			int(rew.get("morality_delta", 0)),
			str(rew.get("item", "无")),
		]
		rew_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rew_lbl.add_theme_font_size_override("font_size", 12)
		rew_lbl.add_theme_color_override("font_color", Color(0.45, 0.31, 0.12))
		journal_detail_box.add_child(rew_lbl)

	# 2. Populate World Regions & Sects Summary Tab
	for c in journal_sects_box.get_children():
		c.queue_free()

	var cur_region_name := ""
	if world_router != null:
		var cr := world_router.get_region_data(world_router.current_region_id)
		cur_region_name = str(cr.get("display_name", world_router.current_region_id))
	var loc_lbl := Label.new()
	loc_lbl.text = "当前所在：%s ｜ 门派坐标标记：%s" % [cur_region_name, "已开启（洛阳城 / 武当山）" if world_sects_marked else "未标记（可询问清风使）"]
	loc_lbl.add_theme_font_size_override("font_size", 13)
	loc_lbl.add_theme_color_override("font_color", Color(0.46, 0.22, 0.16))
	journal_sects_box.add_child(loc_lbl)

	if world_router != null:
		for s in world_router.sect_summaries:
			var card := PanelContainer.new()
			var cst := _make_style(Color(0.89, 0.84, 0.74, 0.96), Color(0.66, 0.56, 0.38, 0.80), 1, 4)
			cst.content_margin_left = 10
			cst.content_margin_right = 10
			cst.content_margin_top = 6
			cst.content_margin_bottom = 6
			card.add_theme_stylebox_override("panel", cst)
			var line := Label.new()
			var m_entry := int(s.get("entry_min_morality", -100))
			var m_join := int(s.get("join_min_morality", -100))
			var gate_str := "不限善恶" if m_join <= -60 else ("入山≥%d / 拜师≥%d" % [m_entry, m_join])
			line.text = "【%s】%s · 内力：%s · 门槛：%s\n%s" % [
				str(s.get("name", "")),
				str(s.get("province", "")),
				str(s.get("qi_vein", "")),
				gate_str,
				str(s.get("brief", "")),
			]
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.add_theme_font_size_override("font_size", 12)
			line.add_theme_color_override("font_color", Color(0.18, 0.15, 0.12))
			card.add_child(line)
			journal_sects_box.add_child(card)

	var items_str := "、".join(inventory_items) if not inventory_items.is_empty() else "无"
	journal_stats_lbl.text = "行囊名录：武学点 %d ｜ 银两 %d ｜ 善恶值 %+d ｜ 信物：%s" % [martial_points, silver, morality, items_str]


func _make_style(bg: Color, border: Color, bw: int = 1, radius: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	return sb


func _make_choice_btn(label_text: String) -> Button:
	var b := Button.new()
	b.text = label_text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color(0.95, 0.91, 0.80))
	var sn := _make_style(Color(0.16, 0.20, 0.20, 0.92), Color(0.68, 0.56, 0.32, 0.80), 1, 4)
	sn.content_margin_left = 10
	sn.content_margin_right = 10
	sn.content_margin_top = 5
	sn.content_margin_bottom = 5
	var sh := _make_style(Color(0.24, 0.30, 0.28, 0.96), Color(0.94, 0.78, 0.42, 0.96), 1, 4)
	sh.content_margin_left = 10
	sh.content_margin_right = 10
	sh.content_margin_top = 5
	sh.content_margin_bottom = 5
	b.add_theme_stylebox_override("normal", sn)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sh)
	return b


func _make_tab_btn(label_text: String) -> Button:
	var b := Button.new()
	b.text = label_text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color(0.90, 0.92, 0.88))
	var sn := _make_style(Color(0.14, 0.19, 0.19, 0.90), Color(0.68, 0.56, 0.34, 0.78), 1, 4)
	sn.content_margin_left = 10
	sn.content_margin_right = 10
	sn.content_margin_top = 4
	sn.content_margin_bottom = 4
	var sh := _make_style(Color(0.22, 0.28, 0.26, 0.95), Color(0.94, 0.78, 0.42, 0.95), 1, 4)
	sh.content_margin_left = 10
	sh.content_margin_right = 10
	sh.content_margin_top = 4
	sh.content_margin_bottom = 4
	b.add_theme_stylebox_override("normal", sn)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sh)
	return b
