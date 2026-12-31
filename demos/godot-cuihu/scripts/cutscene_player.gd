class_name CutscenePlayer
extends Node

## 通用演出系统（看板 #39）。镜头、走位、表情气泡、对白、选项和进战斗都写在 data/cutscenes.json，
## 步骤一条条往下走；写法见 docs/CUTSCENES.md。
##
## - 触发：玩家走进 triggers 的范围自动开演；遭遇点按 E、对话动作 "cutscene:<id>"、别的系统直接 play(id) 也行
## - 站台演员（cast）：遭遇没解决时一直站在地图上，玩家远远就能看见，开演时直接接着演
## - 打完按 after_battle 接收尾；没配演出的遭遇一切照旧
## - 跳过（Esc）：没演完的步骤立刻落到最终状态，一直到下一个选项、战斗或结尾，不会漏掉旗标和奖励

signal started(scene_id: String)
signal finished(scene_id: String)

const DATA_PATH := "res://data/cutscenes.json"
const LINE_MAX := 45 # 一句对白最多几个字，和 DialogueQuestManager 的约定一致
const AUTO_BASE_SEC := 0.9 # 自动播放：一句显示完后停多久，再按字数加
const AUTO_CHAR_SEC := 0.06
const ONCE_ID := "_once" # 临时演出占用的名字
const STEP_BUDGET := 400 # 单帧最多走多少步，写出死循环时不至于卡死
const FACINGS := {"down": 0, "left": 1, "right": 2, "up": 3}
## 每种步骤的必填字段
const STEP_FIELDS := {
	"say": ["who", "text"], "emote": ["who", "kind"], "move": ["who", "to"], "face": ["who", "at"],
	"pose": ["who", "pose"], "swing": ["who"], "art": ["who", "art"], "hit": ["who"], "place": ["who", "at"], "show": ["who"], "hide": ["who"],
	"camera": ["target"], "shake": [], "flash": [], "fade": ["to"], "title": ["text"], "sfx": ["id"], "wait": ["time"],
	"choice": ["options"], "label": ["id"], "goto": ["id"], "if": ["goto"], "flag": ["key"], "action": ["action"],
	"battle": ["encounter"], "travel": ["scene"], "prop": ["node"],
	"hop": ["who", "to"], "item": ["id"], "rope": [], "lamp": ["to"], "prints": ["who"], "end": [],
	"dim": ["to"], "fire": ["id"], "gather": ["who"], "ring": ["at"], "clash": [],
}

## 对白可以换的立绘表情（bust_<名字>_<表情>.png）
const MOODS := ["laugh", "stern", "fierce", "shock", "hurt"]

const BATTLE_WAIT_SEC := 2.0
var _battle_wait: float = 0.0
var _props: Dictionary = {} # 戏里动过的景物：名字 -> [节点, 原来露不露面, 原来的朝向]
## 剧情进度变了就给地图上的人换位置，由 main.gd 接上；连着演两段时中间要换一次
var world_sync: Callable = Callable()

## 门禁和截图模式关掉自动开演，免得老门禁走着走着被演出接管
var auto_trigger: bool = true
## 请求一场遭遇战：Callable(encounter_id, hp_scale) -> bool，由 main.gd 接上
var battle_requester: Callable = Callable()
## 触发器、演员组、分支和选项里的 "cond"，由 main.gd 接上
var conditions: StoryConditions = null

var _art_vfx: WudangSkillVFX
var stage: CutsceneProps # 这段戏临时摆的小东西
var fx: CutsceneFx # 会动的光影：火盆、聚气、对撞、气浪
var _dim_to: float = -1.0 # 最近一次 dim 要到的暗度，-1 是这段戏没用过
var _once_done: Callable = Callable()

var is_playing: bool = false
var auto_play: bool = false # 对白自动往下翻，选项照样等玩家
var scene_id: String = ""
var side: String = ""
var step_index: int = 0
var ui: CutsceneUI
var actors: Dictionary = {} # id -> CutsceneActor，cast_id 那一组；开演时就是正在演的人
var cast_id: String = ""
var groups: Dictionary = {} # cast_id -> 那一组的 actors；同一张地图可以站几组人

var camera_active: bool = false
var camera_dof: Dictionary = {}

var scenes: Dictionary = {}
var casts: Dictionary = {}
var triggers: Array = []
var after_battle: Dictionary = {}

var _main: Node3D
var _player: PlayerController
var _dq: DialogueQuestManager
var _router: WorldRouter
var _gs: GameStateStore
var _audio: AudioManager
var _actor_root: Node3D
var _steps: Array = []
var _flight: int = 0 # 道具飞到第几回了
var _tasks: Array[Dictionary] = [] # {tick: Callable(delta) -> bool, finish: Callable, blocking: bool}
var _waiting: String = "" # "" / "say" / "choice" / "battle"
var _instant: bool = false
var _last_say: Dictionary = {}
var _options: Array = []
var _auto_left: float = 0.0
var _queued_scene: String = "" # 对话里点的演出，等对话和别的面板都关了再开
var _queued_side: String = ""
var _hidden_npcs: Array[Node3D] = []
var _cam_pos: Vector3
var _cam_target: Vector3
var _cam_fov: float = 26.0
var _cam_step: Dictionary = {}
var _cam_from: Dictionary = {}
var _cam_t: float = 0.0
var _cam_time: float = 0.0
var _shake_t: float = 0.0
var _shake_sec: float = 0.0
var _shake_amp: float = 0.0
var _clock: float = 0.0


func setup(p_main: Node3D, p_player: PlayerController, p_router: WorldRouter, p_dq: DialogueQuestManager,
		p_gs: GameStateStore, p_audio: AudioManager, p_battle: BattleManager) -> void:
	_main = p_main
	_player = p_player
	_router = p_router
	_dq = p_dq
	_gs = p_gs
	_audio = p_audio
	_load()
	ui = CutsceneUI.new()
	ui.name = "CutsceneUI"
	add_child(ui)
	ui.advance_clicked.connect(func() -> void:
		if _waiting == "say": # 选选项要点在选项上，点空白处不算
			advance()
	)
	ui.skip_clicked.connect(_skip_pressed)
	ui.auto_clicked.connect(toggle_auto)
	ui.choice_clicked.connect(func(idx: int) -> void:
		if ui.view.confirm_ready():
			choose(idx)
	)
	_actor_root = Node3D.new()
	_actor_root.name = "CutsceneActors"
	_dq.npcs_root.add_child(_actor_root) # 和 NPC 一起在进战斗时隐藏、战后回来
	stage = CutsceneProps.new()
	stage.name = "CutsceneStage"
	_dq.npcs_root.add_child(stage)
	fx = CutsceneFx.new()
	fx.name = "CutsceneFx"
	_dq.npcs_root.add_child(fx)
	_router.region_changing.connect(func(_from: String, _to: String) -> void:
		abort()
		_clear_casts()
	)
	_router.region_changed.connect(func(_region: String, _spawn: String) -> void: sync_cast())
	p_battle.battle_entered.connect(func() -> void:
		if _waiting == "battle":
			_finish()
	)
	_dq.register_action_handler("cutscene:", _on_dialogue_action)
	_dq.dialogue_closed.connect(_on_dialogue_closed)
	(_main.get("save_manager") as SaveManager).slot_loaded.connect(func(_slot: String) -> void: sync_cast()) # 旗标是切图之后才读进来的
	sync_cast()


func _load() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not (parsed is Dictionary):
		push_error("CutscenePlayer: 读不了 " + DATA_PATH)
		return
	var d: Dictionary = parsed
	scenes = d.get("scenes", {})
	casts = d.get("casts", {})
	triggers = d.get("triggers", [])
	after_battle = d.get("after_battle", {})


# ------------------------------------------------------------------ 触发

func _process(delta: float) -> void:
	if is_playing:
		tick(delta)
		return
	_advance_actors(delta)
	if start_queued():
		return
	if auto_trigger:
		check_triggers()


func check_triggers() -> bool:
	if _router.encounters_off or not can_start():
		return false
	var p := _player.position
	for t: Dictionary in triggers:
		if str(t.get("region", "")) != _router.current_region_id or not _is_open(t):
			continue
		var xr: Array = t["x"]
		var zr: Array = t["z"]
		if p.y >= float(t.get("min_y", -99.0)) and p.x >= float(xr[0]) and p.x <= float(xr[1]) and p.z >= float(zr[0]) and p.z <= float(zr[1]):
			return play(str(t["scene"]), _side_of(t))
	return false


## 触发器和演员组共用的开关：遭遇已解决、if_flag 还没有、unless_flag 已经有、once 演过了，都算关
func _is_open(d: Dictionary) -> bool:
	return not _router.is_encounter_cleared(str(d.get("encounter", ""))) \
		and (not d.has("if_flag") or bool(_gs.get_flag(str(d["if_flag"]), false))) \
		and (not d.has("unless_flag") or not bool(_gs.get_flag(str(d["unless_flag"]), false))) \
		and _cond(d) \
		and not (bool(d.get("once", false)) and bool(_gs.get_flag(seen_flag(str(d.get("scene", ""))), false)))


func _cond(d: Dictionary) -> bool:
	return not d.has("cond") or conditions != null and conditions.test(d["cond"])


## 每段演出演完都会记这个旗标，存档里带着
static func seen_flag(id: String) -> String:
	return "cs_seen_" + id


## 对话动作 "cutscene:<演出 id>"：对话关掉后开演
func _on_dialogue_action(action: String) -> void:
	_queued_scene = action.trim_prefix("cutscene:")


func _on_dialogue_closed(npc_id: String) -> void:
	_queued_side = "east"
	for e in _dq.active_npc_entries:
		if str(e["npc_id"]) == npc_id and _player.position.x < (e["node"] as Node3D).position.x:
			_queued_side = "west"


func start_queued() -> bool:
	if _queued_scene == "" or not can_start():
		return false
	var id := _queued_scene
	_queued_scene = ""
	return play(id, _queued_side)


func can_start() -> bool:
	return not is_playing and not _player.controls_locked and not _dq.is_dialogue_open and not _router.is_transition_busy() \
		and not (_main.get("menu_pages") as MenuPages).is_open \
		and not bool(_main.get("in_battle_mode")) and not bool(_main.call("is_battle_transition_locked"))


## 遭遇点按 E 时先问这里：有配演出就开演并返回 true，没有就照旧直接开打
func play_for_encounter(encounter_id: String) -> bool:
	if not auto_trigger:
		return false
	for t: Dictionary in triggers:
		if str(t.get("encounter", "")) == encounter_id and str(t.get("region", "")) == _router.current_region_id and _is_open(t):
			return play(str(t["scene"]), _side_of(t))
	return false


func on_encounter_finished(encounter_id: String, victory: bool) -> void:
	if is_playing: # 别的系统已经接着演了
		return
	var next: Dictionary = after_battle.get(encounter_id, {})
	if next.has("when") and _cond(next["when"]): # 同一场遭遇，剧情走了岔路就接另一段
		next = next["when"]
	if auto_trigger and not next.is_empty() and play(str(next["victory" if victory else "defeat"])):
		return
	sync_cast()


## 别的系统接一段剧情演出（门派切磋打完、上擂台之前）。门禁关了自动开演时返回 false，由调用方走对话
func play_story(id: String) -> bool:
	return auto_trigger and play(id)


## 剧情进度变了：站台演员跟着撤换。正在演就等演完
func refresh_cast() -> void:
	if not is_playing and casts.keys().any(func(cid: String) -> bool: return groups.has(cid) != _should_stand(cid)):
		sync_cast()


func _should_stand(cid: String) -> bool:
	return str(casts[cid].get("region", "")) == _router.current_region_id and _is_open(casts[cid]) \
		and (casts[cid]["actors"] as Dictionary).values().any(_stands)


## 平时就站在地图上的演员：敌人，和写了 "stand" 的人；敌人写 "stand": false 就只在戏里露面，写了 "only" 的群众也是
static func _stands(d: Dictionary) -> bool:
	return not d.has("only") and bool(d.get("stand", str(d.get("enemy", "")) != ""))


## 玩家从哪边来：站位和镜头可以按边各写一份
func _side_of(t: Dictionary) -> String:
	return "east" if _player.position.x >= float(t.get("pivot_x", 0.0)) else "west"


# ------------------------------------------------------------------ 站台演员

## 让地图上的站台演员和当前进度一致：没解决就站着，解决了就撤
func sync_cast() -> void:
	for cid: String in casts:
		if _should_stand(cid):
			_use_cast(cid)
			for a: CutsceneActor in actors.values():
				a.reset_home()
		else:
			_drop_cast(cid)
	if not groups.has(cast_id):
		cast_id = "" if groups.is_empty() else str(groups.keys()[0])
		actors = groups.get(cast_id, {})


## 切到这一组演员，还没站到地图上就先摆上
func _use_cast(cid: String) -> void:
	cast_id = cid
	if groups.has(cid):
		actors = groups[cid]
		return
	actors = {}
	groups[cid] = actors
	var defs: Dictionary = casts[cid]["actors"]
	for id: String in defs:
		if _stands(defs[id]):
			_add_actor(id, defs[id])


func _advance_actors(delta: float) -> void:
	for g: Dictionary in groups.values():
		for a: CutsceneActor in g.values():
			a.advance(delta)
	stage.advance()
	fx.advance(delta)


func _add_actor(id: String, d: Dictionary) -> CutsceneActor:
	var a := CutsceneActor.new()
	a.actor_id = id
	a.def = d
	a.name = "Actor_" + id
	if bool(d.get("player", false)):
		a.setup_player(_player)
		a.row = _player.facing_row
	elif d.has("sheet"):
		a.setup_npc(str(d["sheet"]) + "_sheet.png", str(d["sheet"]) + "_normal.png")
	elif d.has("npc"):
		var nd: Dictionary = _dq.npcs_by_id[str(d["npc"])]
		a.setup_npc(str(nd["sprite_sheet"]), str(nd["normal_sheet"]))
	else:
		a.setup_enemy(str(d["enemy"]))
	if d.has("moves"):
		a.add_moves(str(d["moves"]))
	if bool(d.get("arts", false)):
		a.add_art_sheets(str(_dq.npcs_by_id[str(d["npc"])]["sprite_sheet"]).trim_suffix("_sheet.png"))
	_actor_root.add_child(a)
	if a.player == null:
		if d.has("npc") and not d.has("pos"):
			var np: Array = _dq.npcs_by_id[str(d["npc"])]["pos"]
			a.home = Vector3(float(np[0]), float(np[1]), float(np[2]))
			a.home_row = int(_dq.npcs_by_id[str(d["npc"])].get("facing_row", 0))
		else:
			a.home = _ground(d["pos"])
			a.home_row = int(FACINGS[str(d.get("facing", "down"))])
		a.reset_home()
	actors[id] = a
	return a


func _drop_cast(cid: String) -> void:
	if not groups.has(cid):
		return
	actors = groups[cid]
	for id: String in actors.keys():
		_remove_actor(id)
	groups.erase(cid)
	actors = groups.get(cast_id, {})


func _clear_casts() -> void:
	for cid: String in groups.keys():
		_drop_cast(cid)
	cast_id = ""


func _remove_actor(id: String) -> void:
	var a: CutsceneActor = actors[id]
	a.dispose_emote()
	actors.erase(id)
	_actor_root.remove_child(a)
	a.free()


# ------------------------------------------------------------------ 开演与收场

func play(id: String, from_side: String = "") -> bool:
	if is_playing or not scenes.has(id):
		return false
	var s: Dictionary = scenes[id]
	is_playing = true
	scene_id = id
	if from_side != "":
		side = from_side
	elif side == "":
		side = "east"
	_steps = s["steps"]
	step_index = 0
	_waiting = ""
	_instant = false
	_last_say = {}
	_tasks.clear()
	_cam_step = {}
	camera_dof = {}
	camera_active = false
	_shake_t = 0.0
	_player.controls_locked = true
	_player.velocity = Vector3.ZERO

	_use_cast(str(s["cast"]))
	var defs: Dictionary = casts[cast_id]["actors"]
	for aid: String in defs:
		if defs[aid].has("only") and not (defs[aid]["only"] as Array).has(id): # 只在这几段戏里露面的群众
			continue
		if not actors.has(aid):
			_add_actor(aid, defs[aid])
		if defs[aid].has("npc"):
			for entry in _dq.active_npc_entries:
				if str(entry["npc_id"]) == str(defs[aid]["npc"]):
					(entry["node"] as Node3D).visible = false
					_hidden_npcs.append(entry["node"])

	if bool(casts[cast_id].get("empty", false)): # 夜深了，场上没有别人：演员之外的人都收起来
		for n: Node in _dq.active_npc_entries.map(func(e: Dictionary) -> Node: return e["node"]) + get_tree().get_nodes_in_group("idle_figures"):
			if (n as Node3D).visible:
				(n as Node3D).visible = false
				_hidden_npcs.append(n)

	if str(_steps[0]["do"]) == "hide": # 开场先不露面的，头一帧就藏好
		for a in _who(_steps[0]):
			a.visible = false

	_set_world_ui(false)
	ui.reset()
	ui.visible = true
	started.emit(id)
	return true


## 不改 hud.is_hud_hidden：进战斗时 main 会记下它，战后照着恢复
func _set_world_ui(vis: bool) -> void:
	(_main.get("hud") as CanvasLayer).visible = vis
	_dq.ui_layer.visible = vis
	for entry in _dq.active_npc_entries: # 旁边站着的人不挂名牌
		(entry["name_label"] as Label3D).visible = vis
		var ind := entry["indicator_label"] as Label3D
		ind.visible = vis and ind.text != ""


## cut：半路被打断或进战斗，压暗当场收掉，不能带到别处去
func _teardown(cut: bool = false) -> void:
	is_playing = false
	_waiting = ""
	for id: String in _props: # 门这类景物，戏里动过的都放回原样
		var p: Array = _props[id]
		if is_instance_valid(p[0]):
			(p[0] as Node3D).visible = p[1]
			(p[0] as Node3D).rotation.y = p[2]
	_props.clear()
	stage.clear()
	fx.clear()
	if _dim_to >= 0.0 or _atmo().get_cinematic_dim() > 0.0: # 黑着屏或跳过来的也直接亮，正常演完才慢慢亮回来
		_atmo().set_cinematic_dim(0.0, cut or _instant or ui.fade_rect.color.a > 0.9, 1.2)
		_dim_to = -1.0
	for t: Dictionary in _tasks: # 招式打到一半被打断：人放回原处，压暗和特效都收掉
		if t.has("art"):
			(t["finish"] as Callable).call()
	_tasks.clear()
	if _art_vfx != null: # 招式打完了，拖尾可能还没散
		_art_vfx.clear_all()
	camera_active = false
	camera_dof = {}
	ui.reset()
	ui.visible = false
	_set_world_ui(true)
	for n in _hidden_npcs:
		if is_instance_valid(n):
			n.visible = true
	_hidden_npcs.clear()
	for id: String in actors.keys():
		var a: CutsceneActor = actors[id]
		a.clear_flash()
		if a.player != null:
			_player.set_pose(_player.position, a.row, 0)
		if a.player != null or not _stands(a.def):
			_remove_actor(id)


## 门禁和站台用：演员组在不在地图上
func is_cast_standing(cid: String) -> bool:
	return groups.has(cid) and _should_stand(cid)


func _finish(toast: String = "") -> void:
	var id := scene_id
	var to_battle := _waiting == "battle"
	if id != ONCE_ID:
		_gs.set_flag(seen_flag(id), true)
	_teardown(to_battle)
	if not to_battle:
		_player.controls_locked = false
		for act: Variant in (scenes[id] as Dictionary).get("on_finish", []):
			_dq.run_action(act)
		sync_cast() # 放在 on_finish 后面：它可能改了演员组的开关
		if toast != "":
			_dq.show_toast(toast)
	if id == ONCE_ID:
		var done := _once_done
		_forget_once()
		if done.is_valid():
			done.call()
	finished.emit(id)


## 半路被切图打断：直接收场，不发奖励
func abort() -> void:
	if not is_playing:
		return
	var id := scene_id
	_teardown(true)
	_player.controls_locked = false
	var told := ""
	if id == ONCE_ID: # 武功在开演前就学会了，打断也要告诉玩家
		for st: Dictionary in scenes[id]["steps"]:
			told = str(st.get("toast", told))
		_forget_once()
	sync_cast()
	if told != "":
		_dq.show_toast(told)
	finished.emit(id)


# ------------------------------------------------------------------ 推进

func tick(delta: float) -> void:
	_clock += delta
	_advance_actors(delta)
	ui.advance(delta)
	_point_bubble()
	for t: Dictionary in _tasks.duplicate():
		if bool((t["tick"] as Callable).call(delta)):
			_tasks.erase(t)
	if _waiting == "say" and ui.view.is_text_complete():
		(actors[str(_last_say["who"])] as CutsceneActor).talking = false
		if _next_do() == "choice":
			_waiting = ""
		elif auto_play:
			_auto_left -= delta
			if _auto_left <= 0.0:
				advance()
	if _waiting == "battle" and not bool(_main.call("is_battle_transition_locked")):
		_battle_wait += delta
		if _battle_wait > BATTLE_WAIT_SEC: # 没打成，别把人锁在台上
			_waiting = ""
	_run_until_blocked()
	_update_camera(delta)


func toggle_auto() -> void:
	auto_play = not auto_play
	ui.set_auto(auto_play)


func _point_bubble() -> void:
	ui.view.bubble.visible = false
	if _waiting != "say":
		return
	var a := actors[str(_last_say["who"])] as CutsceneActor
	if not a.is_emoting():
		ui.view.point_bubble(get_viewport().get_camera_3d(), a.get_pos() + a.head_top() - Vector3(0.0, 0.08, 0.0), CutsceneUI.BAR_H)


func _run_until_blocked() -> void:
	var budget := STEP_BUDGET
	while is_playing and _waiting == "" and not _blocked():
		budget -= 1
		if budget < 0:
			push_error("CutscenePlayer: %s 走进了死循环" % scene_id)
			_finish()
			return
		if step_index >= _steps.size():
			_finish()
			return
		var s: Dictionary = _steps[step_index]
		step_index += 1
		_run_step(s)


func _blocked() -> bool:
	return _tasks.any(func(t: Dictionary) -> bool: return bool(t["blocking"]))


## 接下来真正要演的是哪一步：标签、跳转、分支只是换位置，顺着走过去再看
func _next_do() -> String:
	var i := step_index
	for _n in range(STEP_BUDGET):
		if i >= _steps.size():
			return ""
		var s: Dictionary = _steps[i]
		match str(s["do"]):
			"label":
				i += 1
			"goto":
				i = _label_index(str(s["id"]))
			"if":
				i = _label_index(str(s["goto"])) if _test(s) else i + 1
			_:
				return str(s["do"])
	return ""


func advance() -> void:
	if not is_playing:
		return
	if _waiting == "choice":
		if ui.view.confirm_ready():
			choose(ui.view.choice_index)
	elif _waiting == "say":
		if not ui.view.is_text_complete():
			ui.view.complete_text()
			return
		_waiting = ""
		(actors[str(_last_say["who"])] as CutsceneActor).talking = false
		if not (_next_do() in ["say", "choice"]):
			ui.hide_speech()


func choose(idx: int) -> bool:
	if not is_playing or _waiting != "choice" or idx < 0 or idx >= _options.size():
		return false
	var o: Dictionary = _options[idx]
	_waiting = ""
	ui.hide_choices()
	ui.hide_speech()
	if _audio != null:
		_audio.play_ui("sfx_ui_confirm")
	step_index = _label_index(str(o["goto"]))
	return true


## 玩家按 Esc 或点「跳过」。墨幕还没拉完就跳过会提前放开操作，先不理
func _skip_pressed() -> void:
	if not bool(_main.call("is_battle_transition_locked")):
		skip()


func skip() -> void:
	if not is_playing or _waiting in ["choice", "battle"]:
		return
	_instant = true
	for t: Dictionary in _tasks:
		(t["finish"] as Callable).call()
	_tasks.clear()
	if _art_vfx != null:
		_art_vfx.clear_all()
	_waiting = ""
	ui.hide_speech()
	ui.hide_card()
	for a: CutsceneActor in actors.values():
		a.talking = false
		a.hide_emote()
	_run_until_blocked()
	_instant = false


# 演出中在 _input 就把按键收走，别的面板、对话和侠客都收不到
func _input(event: InputEvent) -> void:
	if is_playing and handle_input(event):
		get_viewport().set_input_as_handled()


func handle_input(event: InputEvent) -> bool:
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	if not event.is_pressed() or event.is_echo():
		return true
	var kev := event as InputEventKey
	var key := KEY_NONE
	if kev != null:
		key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
	if key == KEY_ESCAPE:
		_skip_pressed()
	elif key == KEY_A and _waiting != "choice":
		toggle_auto()
	elif event.is_action("interact") or key in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		advance()
	elif _waiting == "choice":
		if key >= KEY_1 and key <= KEY_9:
			if ui.view.confirm_ready():
				choose(key - KEY_1)
		elif event.is_action("move_up"):
			ui.view.select_choice(ui.view.choice_index - 1)
		elif event.is_action("move_down"):
			ui.view.select_choice(ui.view.choice_index + 1)
	return true


# ------------------------------------------------------------------ 步骤

func _run_step(s: Dictionary) -> void:
	var time := float(s.get("time", 0.0))
	match str(s["do"]):
		"say":
			_say(s)
		"emote":
			if not _instant:
				time = float(s.get("time", 0.9))
				for a in _who(s):
					a.show_emote(str(s["kind"]), time)
				_wait_task(s, minf(time, 0.6))
		"move":
			for a in _who(s):
				_move(a, s)
		"face":
			for a in _who(s):
				_face(a, _sided(s["at"]))
		"pose":
			for a in _who(s):
				a.set_pose(str(s["pose"]))
		"swing":
			for a in _who(s):
				if _instant:
					a.set_pose(str(s.get("then", "guard")))
				else:
					_swing(a, s)
		"art":
			if not _instant:
				for a in _who(s):
					_perform_art(a, str(s["art"]), bool(s.get("async", false)))
		"hit":
			if not _instant:
				for a in _who(s):
					a.flash()
				_sfx("sfx_hit_light")
		"place":
			for a in _who(s):
				a.set_pos(_point(s["at"], a))
				a.apply()
		"show", "hide":
			for a in _who(s):
				a.visible = str(s["do"]) == "show"
		"camera":
			_start_camera(s, 0.0 if _instant else time)
			if not _instant:
				_wait_task(s, time)
		"shake":
			if not _instant:
				_shake_sec = float(s.get("time", 0.3))
				_shake_t = _shake_sec
				_shake_amp = float(s.get("amp", 0.06))
		"flash":
			if not _instant:
				ui.flash(Color(str(s.get("color", "#fff6e0"))), float(s.get("time", 0.25)))
		"fade":
			_fade(s, 0.0 if _instant else time)
		"title":
			if not _instant:
				ui.show_card(str(s["text"]), str(s.get("sub", "")), float(s.get("time", 2.2)))
				_wait_task(s, float(s.get("time", 2.2)))
		"sfx":
			_sfx(str(s["id"]), float(s.get("db", 0.0)))
		"wait":
			if not _instant:
				_wait_task(s, time)
		"choice":
			_choice(s)
		"goto":
			step_index = _label_index(str(s["id"]))
		"if":
			if _test(s):
				step_index = _label_index(str(s["goto"]))
		"flag":
			var old: Variant = _gs.get_flag(str(s["key"]), 0)
			_gs.set_flag(str(s["key"]), int(old) + int(s["add"]) if s.has("add") else s.get("value", true))
		"action":
			if bool(s.get("battle", false)): # 别的系统去开战：台上的人和黑边留到真进了战斗再撤
				_waiting = "battle"
				_battle_wait = 0.0
			_dq.run_action(s["action"])
		"battle":
			_waiting = "battle"
			_battle_wait = 0.0
			if not battle_requester.is_valid() or not bool(battle_requester.call(str(s["encounter"]), float(s.get("hp_scale", 1.0)))):
				_waiting = ""
				_finish()
		"travel":
			_travel(s)
		"prop":
			_prop(s, 0.0 if _instant else time)
		"hop":
			for a in _who(s):
				_hop(a, s)
		"item":
			_item(s)
		"rope":
			if s.has("who"):
				stage.tie(actors[str(s["who"][0])], actors[str(s["who"][1])], float(s.get("sag", 0.2)))
			elif s.has("sag"):
				stage.set_sag(float(s["sag"]))
			else:
				stage.untie()
		"lamp":
			_lamp_walk(s, 0.0 if _instant else time)
		"prints":
			for a in _who(s):
				stage.track(a)
		"dim":
			var dark := float(s["to"])
			_dim_to = dark
			_atmo().set_cinematic_dim(dark, _instant or time <= 0.0, absf(dark - _atmo().get_cinematic_dim()) / maxf(time, 0.01))
			if not _instant and time > 0.0: # 跳过时落到最近一次要的暗度：早先那段可能还没走完
				_wait_task(s, time, func() -> void: _atmo().set_cinematic_dim(_dim_to, true))
		"fire":
			if bool(s.get("off", false)):
				fx.douse(str(s["id"]))
			else:
				fx.fire(str(s["id"]), _point(s["at"]), float(s.get("size", 1.0)), float(s.get("energy", 2.6)), bool(s.get("shadow", true)))
		"gather":
			for a in _who(s):
				if bool(s.get("off", false)):
					fx.release(a.actor_id)
				else:
					fx.gather(a, str(s["color"]), 0.0 if _instant else time)
			if not _instant and time > 0.0:
				_wait_task(s, time, fx.settle)
		"ring":
			if not _instant:
				fx.ring(_point(s["at"]), str(s.get("color", "white")), float(s.get("size", 4.0)), float(s.get("time", 0.9)))
		"clash":
			if s.has("who"):
				fx.clash(actors[str(s["who"][0])], actors[str(s["who"][1])], s["color"], float(s.get("push", 0.5)), 0.0 if _instant else time, float(s.get("size", 1.0)))
				if not _instant and time > 0.0:
					_wait_task(s, time, fx.settle)
			else:
				fx.end_clash()
		"end":
			_finish(str(_sided(s.get("toast", ""))))


## 景物动一动：visible 露面或收起，turn 是相对原样转多少度（开门）。演完放回原样
func _prop(s: Dictionary, time: float) -> void:
	var id := str(s["node"])
	if not _props.has(id):
		var found: Node3D = null if _router.active_region_script_ref == null else (_router.active_region_script_ref as Node).find_child(id, true, false) as Node3D
		if found == null:
			push_error("CutscenePlayer: %s 里没有景物 %s" % [scene_id, id])
			return
		_props[id] = [found, found.visible, found.rotation.y]
	var n := _props[id][0] as Node3D
	n.visible = bool(s.get("visible", n.visible))
	if not s.has("turn"):
		return
	var from := n.rotation.y
	var to := float(_props[id][2]) + deg_to_rad(float(s["turn"]))
	if time <= 0.0:
		n.rotation.y = to
		return
	var t := [0.0]
	_tasks.append({
		"blocking": not bool(s.get("async", false)),
		"finish": func() -> void: n.rotation.y = to,
		"tick": func(delta: float) -> bool:
			t[0] += delta
			n.rotation.y = lerpf(from, to, minf(1.0, t[0] / time))
			return t[0] >= time,
	})


## 蹦过去：走一道弧线，height 是最高点。被扔出去、扑过来、滑一跤也用它；face 不写就不转身
func _hop(a: CutsceneActor, s: Dictionary) -> void:
	var from := a.get_pos()
	var to := _point(s["to"], a)
	var land := func() -> void:
		a.set_pos(to)
		if s.has("face"):
			_face(a, _sided(s["face"]))
		a.apply()
	if _instant:
		land.call()
		return
	_glide(s, float(s.get("time", 0.4)), func(u: float) -> void:
		a.set_pos(from.lerp(to, u) + Vector3(0.0, 4.0 * u * (1.0 - u) * float(s.get("height", 0.5)), 0.0)), land)


## 摆东西、挪东西、收东西。who 是拿在谁手上，at 是放在哪；再写 time 就是从原来的地方飞过去
func _item(s: Dictionary) -> void:
	var id := str(s["id"])
	if bool(s.get("off", false)):
		stage.drop(id)
		return
	var holder: CutsceneActor = actors[str(s["who"])] if s.has("who") else null
	var off := Vector3(float(s.get("x", 0.0)), float(s.get("y", 0.0)), float(s.get("z", 0.05 if holder != null else 0.0)))
	var node: Node3D = null
	var pos := off
	if holder != null:
		node = holder.player if holder.player != null else holder
	else:
		pos += _point(s["at"]) - stage.global_position
	var old := stage.item(id)
	var from := old.global_position if old != null else Vector3.ZERO
	_flight += 1 # 同一样东西又动了一回，上一回没飞完的就作废
	var flight := _flight
	var sprite := stage.put(id, str(s.get("art", "")), node, pos, bool(s.get("flat", false)))
	sprite.set_meta("flight", flight)
	if old == null or _instant or float(s.get("time", 0.0)) <= 0.0:
		return
	var rise := float(s.get("height", 0.4))
	sprite.global_position = from # 这一帧就从原处起
	_glide(s, float(s["time"]), func(u: float) -> void:
		var it := stage.item(id) # 每次按名字找：半路收起来了就算了
		if it == null or int(it.get_meta("flight", 0)) != flight:
			return
		var goal := (it.get_parent() as Node3D).to_global(pos)
		it.global_position = from.lerp(goal, u) + Vector3(0.0, 4.0 * u * (1.0 - u) * rise, 0.0), func() -> void:
			var it := stage.item(id)
			if it != null and int(it.get_meta("flight", 0)) == flight:
				it.position = pos)


## 一盏灯走过去；energy 是走到头的亮度，写 0 就是走远了
func _lamp_walk(s: Dictionary, time: float) -> void:
	var l := stage.lamp()
	var up := Vector3(0.0, float(s.get("y", 1.4)), 0.0)
	var to := _point(s["to"]) + up
	var energy := float(s.get("energy", 2.6))
	var from := _point(s["from"]) + up if s.has("from") else l.global_position
	var was := l.light_energy
	var land := func() -> void:
		l.global_position = to
		l.light_energy = energy
	if time <= 0.0:
		land.call()
		return
	l.global_position = from
	_glide(s, time, func(u: float) -> void:
		l.global_position = from.lerp(to, u)
		l.light_energy = lerpf(was, energy, u), land)


## 一段从 0 走到 1 的过程，走完一定落到 land
func _glide(s: Dictionary, time: float, at: Callable, land: Callable) -> void:
	var t := [0.0]
	_tasks.append({
		"blocking": not bool(s.get("async", false)),
		"finish": land,
		"tick": func(delta: float) -> bool:
			t[0] += delta
			if t[0] >= time:
				land.call()
				return true
			at.call(t[0] / time)
			return false,
	})


## 接着演下一段；写了 region、spawn 就先换到那张地图。中间屏幕一直是黑的，下一段自己亮起来
func _travel(s: Dictionary) -> void:
	_finish()
	if s.has("region"):
		_router.travel_to(str(s["region"]), str(s["spawn"]), true)
	if world_sync.is_valid():
		world_sync.call()
	play(str(s["scene"]), side)
	ui.fade_rect.color.a = 1.0


func _atmo() -> AtmosphereSystem:
	return _main.get("atmosphere_system") as AtmosphereSystem


func _test(s: Dictionary) -> bool:
	if s.has("cond"):
		return _cond(s)
	if s.has("side"):
		return side == str(s["side"])
	return bool(_gs.get_flag(str(s["flag"]), false))


func _label_index(id: String) -> int:
	for i in range(_steps.size()):
		if str(_steps[i]["do"]) == "label" and str(_steps[i]["id"]) == id:
			return i + 1
	push_error("CutscenePlayer: %s 没有标签 %s" % [scene_id, id])
	return _steps.size()


## 默认等这一步做完再走下一步；写了 "async": true 就边做边往下走
## on_skip：等到一半被跳过时，把该到的样子一步到位
func _wait_task(s: Dictionary, sec: float, on_skip: Callable = func() -> void: pass) -> void:
	var left := [sec]
	_tasks.append({
		"blocking": not bool(s.get("async", false)),
		"finish": on_skip,
		"tick": func(delta: float) -> bool:
			left[0] -= delta
			return left[0] <= 0.0,
	})


func _say(s: Dictionary) -> void:
	_last_say = s.duplicate()
	_last_say["who"] = _sided(s["who"])
	if _instant:
		return
	_show_say(_last_say)
	(actors[str(_last_say["who"])] as CutsceneActor).talking = true
	_waiting = "say"


func _show_say(s: Dictionary) -> void:
	var d: Dictionary = (actors[str(s["who"])] as CutsceneActor).def
	var npc: Dictionary = _dq.npcs_by_id.get(str(d.get("npc", "")), {})
	if bool(d.get("player", false)):
		npc = {"name": _gs.character_name}
	var file := _mood_file(_portrait_file(d), str(s.get("mood", "")))
	var tex := _portrait(file)
	if tex == null: # 没有头像就从精灵表里裁出脸
		tex = _sprite_face(str(d["sheet"]) + "_sheet.png" if d.has("sheet") else str(npc.get("sprite_sheet", "")), d.get("face", [8, 12, 48, 48]))
	ui.view.show_speech(str(s.get("name", d.get("name", npc.get("name", "")))), str(d.get("title", npc.get("title", ""))),
		tex, file, str(_sided(s["text"])).replace("{name}", _gs.character_name))
	_auto_left = AUTO_BASE_SEC + ui.view.text_lbl.text.length() * AUTO_CHAR_SEC


func _portrait_file(d: Dictionary) -> String:
	var file := str(d.get("portrait", ""))
	if file == "" and d.has("npc"):
		file = _dq.get_portrait_filename_for_npc(str(d["npc"]))
	return "hero_face" if file == "" and bool(d.get("player", false)) else file


## 同一个人换表情：立绘按 <名字>_<表情> 找，还没画就用平时那张
static func _mood_file(file: String, mood: String) -> String:
	var moody := file.get_basename() + "_" + mood + ".png"
	return moody if mood != "" and SpeechView.bust_for(moody) != "" else file


func _portrait(file: String) -> Texture2D:
	if file == "hero_face" or file.begins_with("hero_face_"):
		return InkUI.tex("portraits/hero_face")
	return TextureLoader.load_tex(file) if file != "" else null


static func _sprite_face(sheet: String, box: Array) -> Texture2D:
	var tex := TextureLoader.load_tex(sheet) if sheet != "" else null
	if tex == null:
		return null
	var face := AtlasTexture.new()
	face.atlas = tex
	face.region = Rect2(box[0], box[1], box[2], box[3])
	return face


func _choice(s: Dictionary) -> void:
	_options = (s["options"] as Array).filter(func(o: Dictionary) -> bool:
		return _cond(o) and (not o.has("unless_flag") or not bool(_gs.get_flag(str(o["unless_flag"]), false))))
	if _options.is_empty():
		push_error("CutscenePlayer: %s 的选项全被藏起来了，当作没有这一步" % scene_id)
		return
	if not ui.view.visible: # 跳过来的，或前面的对白已经收了：把最后一句摆回来，不然不知道在选什么
		if _last_say.is_empty():
			ui.view.show_speech("", "", null, "", "")
		else:
			_show_say(_last_say)
		ui.view.complete_text()
	_instant = false
	ui.show_choices(_options)
	_waiting = "choice"


func _move(a: CutsceneActor, s: Dictionary) -> void:
	var route: Array[Vector3] = []
	var raw: Variant = _sided(s["to"])
	for p: Variant in (raw as Array if raw is Array and not (raw as Array).is_empty() and not _is_num(raw[0]) else [raw]):
		route.append(_point(p, a))
	var speed := float(s.get("speed", 4.6 if bool(s.get("run", false)) else 2.4))
	var arrive := func() -> void:
		a.set_pos(route[-1])
		a.moving = false
		if s.has("face"):
			_face(a, _sided(s["face"]))
		a.apply()
	if _instant:
		var from := a.get_pos() if route.size() == 1 else route[-2]
		a.face_dir(Vector2(route[-1].x - from.x, route[-1].z - from.z))
		arrive.call()
		return
	a.pose = "idle"
	a.moving = true
	a.running = bool(s.get("run", false))
	var idx := [0]
	_tasks.append({
		"blocking": not bool(s.get("async", false)),
		"finish": arrive,
		"tick": func(delta: float) -> bool:
			var left := speed * delta
			while idx[0] < route.size():
				var here := a.get_pos()
				var goal := route[idx[0]]
				var d := Vector2(goal.x - here.x, goal.z - here.z)
				if d.length() > left:
					a.face_dir(d)
					var next := Vector2(here.x, here.z) + d.normalized() * left
					a.set_pos(_ground([next.x, next.y]))
					return false
				left -= d.length()
				a.set_pos(goal)
				idx[0] += 1
			arrive.call()
			return true,
	})


func _face(a: CutsceneActor, at: Variant) -> void:
	if at is String and FACINGS.has(at):
		a.row = int(FACINGS[at])
		a.apply()
	else:
		a.face_point(_point(at, a))


## 比划一刀：蓄力、劈出、收招
func _swing(a: CutsceneActor, s: Dictionary) -> void:
	var t := [0.0]
	a.set_pose("windup")
	var stop := func() -> void: a.set_pose(str(s.get("then", "guard")))
	_tasks.append({
		"blocking": not bool(s.get("async", false)),
		"finish": stop,
		"tick": func(delta: float) -> bool:
			var before: float = t[0]
			t[0] += delta
			if before < 0.32 and t[0] >= 0.32:
				a.set_pose("slash")
				_sfx(str(s.get("sfx", "sfx_sword_slash")), -3.0)
			elif before < 0.48 and t[0] >= 0.48:
				a.set_pose("recover")
			if t[0] < 0.75:
				return false
			stop.call()
			return true,
	})


## 把一门武功打一遍，动作和特效同战斗（ArtShow）
func _perform_art(a: CutsceneActor, art: String, is_async: bool) -> void:
	if not ArtShow.has_show(art):
		return
	if _art_vfx == null:
		_art_vfx = WudangSkillVFX.new()
		_art_vfx.name = "ArtShowVFX"
		_main.add_child(_art_vfx)
	var show := ArtShow.new()
	show.vfx = _art_vfx
	show.on_shake = func(amp: float) -> void:
		_shake_sec = 0.3
		_shake_t = _shake_sec
		_shake_amp = amp
	show.on_sfx = func(id: String) -> void:
		if id != "":
			_sfx(id, -3.0)
	show.start(a, art)
	_tasks.append({"art": true, "blocking": not is_async, "finish": func() -> void:
		show.finish()
		_art_vfx.clear_all(), "tick": show.tick})


## 挡镜头的人先藏起来，收场时（演完、跳过、被打断）自动放回来
func hide_until_end(n: Node3D) -> void:
	n.visible = false
	_hidden_npcs.append(n)


## 临时编的一段演出（学武功时师徒各打一手）：不记旗标，演完就丢
func play_once(scene: Dictionary, cast: Dictionary, on_done: Callable) -> bool:
	if not auto_trigger or not can_start():
		return false
	scenes[ONCE_ID] = scene
	casts[ONCE_ID] = cast
	scene["cast"] = ONCE_ID
	_once_done = on_done
	if play(ONCE_ID):
		return true
	_forget_once()
	return false


func _forget_once() -> void:
	scenes.erase(ONCE_ID)
	casts.erase(ONCE_ID)
	groups.erase(ONCE_ID)
	if not groups.has(cast_id):
		cast_id = "" if groups.is_empty() else str(groups.keys()[0])
		actors = groups.get(cast_id, {})
	_once_done = Callable()


func _fade(s: Dictionary, sec: float) -> void:
	var from := ui.fade_rect.color.a
	var to := float(s["to"])
	if sec <= 0.0:
		ui.fade_rect.color.a = to
		return
	var t := [0.0]
	_tasks.append({
		"blocking": not bool(s.get("async", false)),
		"finish": func() -> void: ui.fade_rect.color.a = to,
		"tick": func(delta: float) -> bool:
			t[0] = minf(t[0] + delta, sec)
			ui.fade_rect.color.a = lerpf(from, to, t[0] / sec)
			return t[0] >= sec,
	})


func _sfx(id: String, db: float = 0.0) -> void:
	if _audio != null and not _instant:
		_audio.play_sfx(id, db)


# ------------------------------------------------------------------ 取值

## {"east": 甲, "west": 乙} 按玩家来的方向取一份，其他值原样返回
func _sided(v: Variant) -> Variant:
	if v is Dictionary and (v as Dictionary).has("east") and (v as Dictionary).has("west"):
		return v[side]
	return v


static func _is_num(v: Variant) -> bool:
	return v is float or v is int


func _who(s: Dictionary) -> Array[CutsceneActor]:
	var out: Array[CutsceneActor] = []
	var who: Variant = _sided(s["who"])
	for id: Variant in (who as Array if who is Array else [who]):
		out.append(actors[str(id)])
	return out


## 地点可以写：[x, z]、marks 里的名字、演员 id、"home"（自己的站台位置）、{"mid": [甲, 乙]}
func _point(ref: Variant, me: CutsceneActor = null) -> Vector3:
	var v: Variant = _sided(ref)
	if v is Dictionary and (v as Dictionary).has("mid"):
		var pair: Array = v["mid"]
		return (_point(pair[0], me) + _point(pair[1], me)) * 0.5
	if v is Array:
		return _ground(v)
	var id := str(v)
	if id == "home" and me != null:
		return me.home
	if actors.has(id):
		return (actors[id] as CutsceneActor).get_pos()
	return _ground(_sided((casts[cast_id]["marks"] as Dictionary)[id]))


func _ground(xz: Array) -> Vector3:
	var p := Vector2(float(xz[0]), float(xz[1]))
	if xz.size() > 2: # [x, z, y]：屋顶这类走不上去的地方，自己写高度
		return Vector3(p.x, float(xz[2]), p.y)
	var h := _player._sample_current_walkable_height(p, casts[cast_id].get("upper", false) == true) # 茶楼上的戏写 "upper": true
	return Vector3(p.x, h if h > -900.0 else _player.position.y, p.y)


# ------------------------------------------------------------------ 镜头

func _start_camera(s: Dictionary, sec: float) -> void:
	if not camera_active:
		_cam_pos = _main.get("cam_cur_pos")
		_cam_target = _main.get("cam_cur_target")
		_cam_fov = _main.get("cam_cur_fov")
		camera_active = true
	_cam_from = {"pos": _cam_pos, "target": _cam_target, "fov": _cam_fov}
	_cam_step = s
	_cam_t = 0.0
	_cam_time = sec
	camera_dof = s.get("dof", {})
	_apply_camera_step(1.0 if sec <= 0.0 else 0.0)


## 机位写法和默认镜头一致：目标点 + 距离 + 俯角 + 偏转
func _apply_camera_step(u: float) -> void:
	var look := _point(_cam_step["target"]) + Vector3(0.0, float(_cam_step.get("look_h", 1.0)), 0.0)
	var pitch := deg_to_rad(float(_cam_step.get("pitch", 13.0)))
	var yaw := deg_to_rad(float(_sided(_cam_step.get("yaw", 0.0))))
	var pos := look + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * float(_cam_step.get("dist", 10.0))
	var k := smoothstep(0.0, 1.0, u)
	_cam_pos = (_cam_from["pos"] as Vector3).lerp(pos, k)
	_cam_target = (_cam_from["target"] as Vector3).lerp(look, k)
	_cam_fov = lerpf(_cam_from["fov"], float(_cam_step.get("fov", 26.0)), k)


func _update_camera(delta: float) -> void:
	_shake_t = maxf(0.0, _shake_t - delta)
	if not camera_active:
		return
	if _cam_t < _cam_time:
		_cam_t = minf(_cam_time, _cam_t + delta)
		_apply_camera_step(_cam_t / _cam_time)
	elif bool(_cam_step.get("track", false)):
		_apply_camera_step(1.0)


func camera_pose() -> Dictionary:
	return {"pos": _cam_pos, "target": _cam_target, "fov": _cam_fov}


func camera_shake() -> Vector3:
	if _shake_t <= 0.0:
		return Vector3(sin(_clock * 47.0), cos(_clock * 61.0), 0.0) * fx.rumble()
	var k := _shake_t / _shake_sec
	return Vector3(sin(_clock * 58.0) * 0.75, cos(_clock * 79.0) * 0.65, 0.0) * _shake_amp * k * k


# ------------------------------------------------------------------ 数据检查（门禁用）

func validate_data() -> Array[String]:
	var errs: Array[String] = []
	for t: Dictionary in triggers:
		if not scenes.has(str(t.get("scene", ""))) or not _router.regions_by_id.has(str(t.get("region", ""))):
			errs.append("trigger %s：演出或区域不存在" % str(t.get("id", "")))
		elif str(t.get("encounter", "")) == "" and not t.has("cond") and not bool(t.get("once", false)) and not _sets_flag(str(t["scene"]), str(t.get("unless_flag", ""))):
			errs.append("trigger %s：演完会立刻重播，要写 encounter、once，或让演出自己记下 unless_flag" % str(t.get("id", "")))
		_check_cond(t, "trigger " + str(t.get("id", "")), errs)
	for did: String in _dq.dialogues_by_id:
		for hit in RegEx.create_from_string("cutscene:(\\w+)").search_all(JSON.stringify(_dq.dialogues_by_id[did])):
			if not scenes.has(hit.get_string(1)):
				errs.append("对话 %s：没有演出 %s" % [did, hit.get_string(1)])
	for enc: String in after_battle:
		var branches: Array = [after_battle[enc]]
		if (after_battle[enc] as Dictionary).has("when"):
			branches.append(after_battle[enc]["when"])
			if not (after_battle[enc]["when"] as Dictionary).has("cond"):
				errs.append("after_battle %s.when 没写 cond" % enc)
		for next: Dictionary in branches:
			_check_cond(next, "after_battle " + enc, errs)
			for k: String in ["victory", "defeat"]:
				if not scenes.has(str(next.get(k, ""))):
					errs.append("after_battle %s.%s 指向不存在的演出" % [enc, k])
	for cid: String in casts:
		if not _router.regions_by_id.has(str(casts[cid].get("region", ""))):
			errs.append("演员组 %s：区域不存在" % cid)
		if casts[cid].has("once"):
			errs.append("演员组 %s：once 只有触发器能写，用 unless_flag" % cid)
		_check_cond(casts[cid], "演员组 " + cid, errs)
		for aid: String in casts[cid]["actors"]:
			var sheet := str(casts[cid]["actors"][aid].get("sheet", ""))
			if sheet != "" and TextureLoader.load_tex(sheet + "_sheet.png") == null:
				errs.append("演员组 %s：没有精灵表 %s" % [cid, sheet])
			for k: String in ["moves", "enemy"]:
				var variant := str(casts[cid]["actors"][aid].get(k, ""))
				if variant == "":
					continue
				var p := BattleUnit.resolve_enemy_sprite_paths(variant)
				if TextureLoader.load_tex(str(p["walk_sheet"])) == null or TextureLoader.load_tex(str(p["combat_sheet"])) == null:
					errs.append("演员组 %s：没有战斗精灵 %s" % [cid, variant])
			for sid: Variant in casts[cid]["actors"][aid].get("only", []):
				if not scenes.has(str(sid)):
					errs.append("演员组 %s：%s 的 only 里没有演出 %s" % [cid, aid, sid])
			var npc := str(casts[cid]["actors"][aid].get("npc", ""))
			if npc != "" and not _dq.npcs_by_id.has(npc):
				errs.append("演员组 %s：没有 NPC %s" % [cid, npc])
			if npc == "" and casts[cid]["actors"][aid].has("arts"):
				errs.append("演员组 %s：%s 写了 arts，要配 npc" % [cid, aid])
	for id: String in scenes:
		_validate_scene(id, errs)
	return errs


## 有人平时就站在地图上，却没写什么时候撤的演员组。只在戏里露面的敌人要写 "stand": false
func never_leaving() -> Array:
	return casts.keys().filter(func(cid: String) -> bool:
		return (casts[cid]["actors"] as Dictionary).values().any(_stands) \
			and not ["encounter", "if_flag", "unless_flag", "cond"].any(func(k: String) -> bool: return casts[cid].has(k)))


func _check_cond(d: Dictionary, at: String, errs: Array[String]) -> void:
	var err := conditions.check_syntax(d["cond"]) if d.has("cond") and conditions != null else ""
	if err != "":
		errs.append("%s：%s" % [at, err])


func _sets_flag(id: String, flag: String) -> bool:
	return flag != "" and (scenes[id]["steps"] as Array).any(func(s: Dictionary) -> bool: return s.get("do") == "flag" and s.get("key") == flag)


func _validate_scene(id: String, errs: Array[String]) -> void:
	var s: Dictionary = scenes[id]
	if not casts.has(str(s.get("cast", ""))):
		errs.append(id + "：没有这组演员")
		return
	var c: Dictionary = casts[str(s["cast"])]
	var cast_defs: Dictionary = c["actors"]
	var here := cast_defs.keys().filter(func(w: String) -> bool: return not cast_defs[w].has("only") or (cast_defs[w]["only"] as Array).has(id))
	var refs: Array = here + (c.get("marks", {}) as Dictionary).keys() + FACINGS.keys() + ["home"]
	var labels: Array[String] = []
	for st: Dictionary in s["steps"]:
		if str(st.get("do", "")) == "label":
			if labels.has(str(st["id"])):
				errs.append("%s：标签 %s 重复" % [id, st["id"]])
			labels.append(str(st["id"]))
	for i in range((s["steps"] as Array).size()):
		var st: Dictionary = s["steps"][i]
		var kind := str(st.get("do", ""))
		var at := "%s 第 %d 步 %s" % [id, i + 1, kind]
		if not STEP_FIELDS.has(kind):
			errs.append(at + "：没有这种步骤")
			continue
		for f: String in STEP_FIELDS[kind]:
			if not st.has(f):
				errs.append("%s：缺 %s" % [at, f])
		if st.has("who"):
			var who: Variant = (st["who"] as Dictionary).values() if st["who"] is Dictionary else st["who"]
			for w: Variant in (who as Array if who is Array else [who]):
				if not cast_defs.has(str(w)):
					errs.append("%s：没有演员 %s" % [at, w])
				elif kind == "pose" and str(st.get("pose", "")) == "down" and not _can_lie(cast_defs[str(w)]):
					errs.append("%s：%s 没有趴着的图" % [at, w])
				elif kind == "pose" and CutsceneActor.HURT_POSES.has(str(st.get("pose", ""))) and not CutsceneActor.has_hurt_art(_sheet_of(cast_defs[str(w)])):
					errs.append("%s：%s 没有被震倒的图" % [at, w])
				elif not here.has(str(w)):
					errs.append("%s：%s 不在这段戏里（only）" % [at, w])
		for f: String in ["target", "at", "face"] + (["to"] if kind in ["move", "hop", "lamp"] else []) + (["from"] if kind == "lamp" else []):
			if st.has(f):
				_validate_ref(st[f], refs, at, errs)
		if kind == "say":
			for line: Variant in ((st["text"] as Dictionary).values() if st["text"] is Dictionary else [st["text"]]):
				if str(line).length() > LINE_MAX:
					errs.append("%s：对白超过 %d 字" % [at, LINE_MAX])
			if st.has("mood") and not str(st["mood"]) in MOODS:
				errs.append("%s：没有表情 %s" % [at, st["mood"]])
		if kind == "emote" and not CutsceneActor.EMOTES.has(str(st["kind"])):
			errs.append("%s：没有表情 %s" % [at, st["kind"]])
		if kind == "art" and not ArtShow.has_show(str(st["art"])):
			errs.append("%s：没有武功演示 %s" % [at, st["art"]])
		if kind == "rope" and st.has("who") and not (st["who"] is Array and (st["who"] as Array).size() == 2):
			errs.append(at + "：绳子的 who 要写两个人")
		if kind == "item" and not bool(st.get("off", false)):
			if st.has("who") == st.has("at"):
				errs.append(at + "：who 和 at 要写一个，也只能写一个")
			if st.has("art") and TextureLoader.load_tex("cut_%s.png" % str(st["art"])) == null:
				errs.append("%s：没有小道具图 cut_%s.png" % [at, st["art"]])
		if kind == "fire" and st.has("at") == bool(st.get("off", false)):
			errs.append(at + "：点火要写 at，熄火写 off")
		if kind == "dim" and st.has("to") and (float(st["to"]) < 0.0 or float(st["to"]) > 0.85):
			errs.append(at + "：to 在 0 到 0.85 之间")
		if kind == "clash" and st.has("who") and not (st["who"] is Array and (st["who"] as Array).size() == 2 and st.get("color") is Array and (st["color"] as Array).size() == 2):
			errs.append(at + "：who 要写两个人，color 要写两种颜色")
		if kind in ["gather", "ring", "clash"] and not bool(st.get("off", false)):
			var tones: Variant = st.get("color", "" if kind == "gather" else "white")
			for tone: Variant in (tones as Array if kind == "clash" and tones is Array else [tones]):
				if not CutsceneFx.COLORS.has(str(tone)):
					errs.append("%s：没有颜色 %s" % [at, tone])
		if kind == "goto" and not labels.has(str(st["id"])) or kind == "if" and not labels.has(str(st["goto"])):
			errs.append(at + "：跳转标签不存在")
		if kind == "if" and not st.has("flag") and not st.has("side") and not st.has("cond"):
			errs.append(at + "：要写 flag、side 或 cond")
		_check_cond(st, at, errs)
		if kind == "travel" and (not scenes.has(str(st["scene"])) or st.has("region") and not ((_router.regions_by_id.get(str(st["region"]), {}) as Dictionary).get("spawns", {}) as Dictionary).has(str(st.get("spawn", "")))):
			errs.append(at + "：区域或演出不存在")
		if kind == "choice":
			if (st["options"] as Array).all(func(o: Dictionary) -> bool: return o.has("unless_flag") or o.has("cond")):
				errs.append(at + "：至少留一个不带 unless_flag、cond 的选项，不然可能一个都不剩")
			for o: Dictionary in st["options"]:
				_check_cond(o, at, errs)
				if not labels.has(str(o.get("goto", ""))):
					errs.append("%s：选项「%s」的标签不存在" % [at, o.get("label", "")])


func _sheet_of(d: Dictionary) -> String:
	if bool(d.get("player", false)):
		return "swordsman_sheet.png"
	if d.has("sheet"):
		return str(d["sheet"]) + "_sheet.png"
	return str((_dq.npcs_by_id.get(str(d.get("npc", "")), {}) as Dictionary).get("sprite_sheet", ""))


func _can_lie(d: Dictionary) -> bool:
	return CutsceneActor.prone_stem(_sheet_of(d), str(d.get("moves", d.get("enemy", "")))) != ""


func _validate_ref(v: Variant, refs: Array, at: String, errs: Array[String]) -> void:
	if v is Dictionary:
		for sub: Variant in (v as Dictionary).values():
			_validate_ref(sub, refs, at, errs)
	elif v is Array:
		if not (v as Array).is_empty() and not _is_num(v[0]):
			for sub: Variant in v:
				_validate_ref(sub, refs, at, errs)
	elif not refs.has(str(v)):
		errs.append("%s：没有地点 %s" % [at, v])
