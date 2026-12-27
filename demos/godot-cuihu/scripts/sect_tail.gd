class_name SectTail
extends Node3D

## 夜里跟踪一个人（任务 #108《半个时辰》）：他沿着山路自己走，玩家自己操作着跟在后面。
## - 离得太近，他听见脚步，停下来回头；这时还不退开或者还在动，就被发现
## - 走到几处拐弯他会停下来听一听，先冒个问号，再回头：回头时玩家要站住不动，或者离得够远
## - 离得太远超过几秒就跟丢
## 被发现或跟丢都从最近走过的那处拐弯重来，重来过两次以后放宽。不存档，出了这张图就算作罢。
## 数据在 sect_content.json 支线步骤的 tail 里：speed、near、far、hear、path（[x, z] 或 [x, z, "look"]）

signal finished
signal failed(why: String)

enum Mood { WALK, ALERT, LOOK, RESUME }

const ALERT_SEC := 0.9 # 冒问号到回头，留给玩家站住的时间
const LOOK_SEC := 1.5
const LOST_SEC := 3.0
const NEAR_GRACE := 0.7
const FADE_SEC := 0.35
const STILL_SPEED := 0.35 # 比这慢就算站住了
const EASE := 0.12 # 每多重来一次放宽多少，最多两次

var actor: CutsceneActor
var player: PlayerController
var ground: Callable
var mood := Mood.WALK
var retries := 0
var over := false
var locked := false # 等着重来，操作是这里锁上的
var _cfg: Dictionary = {}
var _path: Array = []
var _next := 1
var _save := 0 # 重来时从路上哪一点起
var _t := 0.0
var _near_t := 0.0
var _far_t := 0.0
var _last := Vector2.ZERO
var _pace := 0.0
var _cover: ColorRect


func setup(cfg: Dictionary, p_actor: CutsceneActor, p_player: PlayerController, p_ground: Callable, p_cover: ColorRect) -> void:
	name = "SectTail"
	_cfg = cfg
	_path = cfg["path"]
	actor = p_actor
	player = p_player
	ground = p_ground
	add_child(actor)
	_cover = p_cover
	_cover.get_parent().reparent(self)
	restart(0)
	_uncover()


## 盖住整个画面的黑幕：演出收场到这边摆好人之间不露馅
static func black_cover(parent: Node) -> ColorRect:
	var layer := CanvasLayer.new()
	layer.name = "TailCover"
	layer.layer = 90
	var rect := ColorRect.new()
	rect.color = Color.BLACK
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	parent.add_child(layer)
	return rect


func _uncover() -> void:
	locked = false
	player.controls_locked = false
	create_tween().tween_property(_cover, "color:a", 0.0, FADE_SEC)


## 两个人都摆回路上第 i 点：他在前，玩家退后几步
func restart(i: int) -> void:
	_save = i
	_next = i + 1
	mood = Mood.WALK
	_t = 0.0
	_near_t = 0.0
	_far_t = 0.0
	over = false
	actor.set_pos(_at(_xz(i)))
	actor.face_point(_at(_xz(_next)))
	actor.hide_emote()
	var back: Array = _cfg["starts"][str(i)]
	var here := _at(Vector2(back[0], back[1]))
	player.set_pose(here, WorldRouter._facing_vec_to_row(_xz(i) - Vector2(here.x, here.z)), 0)
	_last = Vector2(here.x, here.z)
	_pace = 0.0


func again() -> void:
	if is_queued_for_deletion(): # 黑幕刚合上就出了这张图
		return
	retries += 1
	restart(_save)
	_uncover()


func gap() -> float:
	return Vector2(player.position.x - actor.position.x, player.position.z - actor.position.z).length()


func near_limit() -> float:
	return float(_cfg["near"]) * (1.0 - EASE * mini(retries, 2))


func far_limit() -> float:
	return float(_cfg["far"]) * (1.0 + EASE * mini(retries, 2))


func _xz(i: int) -> Vector2:
	return Vector2(float(_path[i][0]), float(_path[i][1]))


func _at(p: Vector2) -> Vector3:
	return Vector3(p.x, float(ground.call(p)), p.y)


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if over or delta <= 0.0:
		return
	var here := Vector2(player.position.x, player.position.z)
	_pace = lerpf(_pace, here.distance_to(_last) / delta, minf(1.0, delta * 12.0))
	_last = here
	actor.advance(delta)
	var d := gap()
	_far_t = _far_t + delta if d > far_limit() else 0.0
	if _far_t > LOST_SEC:
		_fail("lost")
		return
	match mood:
		Mood.WALK:
			_near_t = _near_t + delta if d < near_limit() else 0.0
			if _near_t > 0.0:
				_stop(Mood.ALERT, "ask")
			else:
				_walk(delta)
		Mood.ALERT:
			_t -= delta
			if _t <= 0.0:
				mood = Mood.LOOK
				_t = LOOK_SEC
				actor.face_point(player.position)
		Mood.LOOK:
			_t -= delta
			var seen := d < near_limit() or d < float(_cfg["hear"]) and _pace > STILL_SPEED
			_near_t = _near_t + delta if seen else 0.0
			if _near_t > NEAR_GRACE * 0.5:
				_fail("seen")
			elif _t <= 0.0:
				mood = Mood.RESUME
				_t = 0.4
				actor.hide_emote()
				actor.face_point(_at(_xz(_next)))
		Mood.RESUME: # 转回去，走开两步才又开始听
			_t -= delta
			_walk(delta)
			if _t <= 0.0:
				mood = Mood.WALK
				_near_t = 0.0


func _stop(to: Mood, emote: String) -> void:
	mood = to
	_t = ALERT_SEC
	_near_t = 0.0
	actor.moving = false
	actor.show_emote(emote, ALERT_SEC + LOOK_SEC)
	actor.apply()


func _walk(delta: float) -> void:
	var left := float(_cfg["speed"]) * delta
	var here := Vector2(actor.position.x, actor.position.z)
	var goal := _xz(_next)
	actor.moving = true
	if here.distance_to(goal) > left:
		var dir := (goal - here).normalized()
		actor.face_dir(dir)
		actor.set_pos(_at(here + dir * left))
		return
	actor.set_pos(_at(goal))
	if _next >= _path.size() - 1:
		over = true
		actor.moving = false
		actor.apply()
		finished.emit()
		return
	var turn: bool = (_path[_next] as Array).size() > 2
	if (_cfg["starts"] as Dictionary).has(str(_next)):
		_save = _next
	_next += 1
	if turn:
		_stop(Mood.ALERT, "ask")


func _fail(why: String) -> void:
	over = true
	actor.moving = false
	if why == "seen":
		actor.face_point(player.position)
		actor.show_emote("alert", 1.2)
	actor.apply()
	failed.emit(why)
	locked = true
	player.controls_locked = true
	var tw := create_tween()
	tw.tween_interval(1.1)
	tw.tween_property(_cover, "color:a", 1.0, FADE_SEC)
	tw.tween_callback(again)


static func validate(cfg: Dictionary, at: String) -> Array[String]:
	var errs: Array[String] = []
	for k: String in ["region", "spawn", "npc", "moves", "hint", "seen", "lost", "scene"]:
		if str(cfg.get(k, "")) == "":
			errs.append("%s tail needs %s" % [at, k])
	var path: Array = cfg.get("path", [])
	var starts: Dictionary = cfg.get("starts", {})
	if path.size() < 2 or not starts.has("0"):
		errs.append(at + " tail needs a path and starts for point 0")
	if path.any(func(p: Variant) -> bool: return not p is Array or (p as Array).size() < 2) or starts.values().any(func(p: Variant) -> bool: return not p is Array or (p as Array).size() < 2):
		errs.append(at + " tail points need x and z")
	if BattleUnit.resolve_enemy_sprite_paths(str(cfg.get("moves", ""))).is_empty() or TextureLoader.load_tex(str(BattleUnit.resolve_enemy_sprite_paths(str(cfg.get("moves", "")))["walk_sheet"])) == null:
		errs.append("%s tail has no sprites for %s" % [at, cfg.get("moves", "")])
	for i: String in starts:
		if not i.is_valid_int() or int(i) < 0 or int(i) >= path.size() - 1:
			errs.append("%s tail start %s is not on the path" % [at, i])
	if not float(cfg.get("near", 0)) < float(cfg.get("hear", 0)) or not float(cfg.get("hear", 0)) < float(cfg.get("far", 0)) or float(cfg.get("speed", 0)) <= 0.0:
		errs.append(at + " tail needs speed and near < hear < far")
	return errs
