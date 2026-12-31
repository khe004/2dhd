class_name CutsceneActor
extends Node3D

## 演出里的一个角色（看板 #39）。三种来源，对外用法一样：
## - 敌人：走路表 + 出招表（data 里写 "enemy"）
## - 地图上的 NPC：演出期间替它站位，原 NPC 先藏起来（写 "npc"）
## - 主角：不另造节点，直接摆 PlayerController，跟随镜头和脚步声照常工作（写 "player": true）

const EMOTES := ["alert", "ask", "dots", "anger", "sweat", "laugh"]
const EMOTE_CELL := 22
const DEFAULT_HEIGHT := 1.30
const WALK_FPS := 8.0
const RUN_FPS := 10.5
const TALK_FPS := 3.0
const FLASH_SEC := 0.12
const PRONE_CELL := Vector2(96.0, 48.0) # 趴着的图：上面一格头朝右，下面一格头朝左，脚底线 y=44
const PRONE_GRID := Vector2(1.0, 2.0)
const PRONE_Y := 20.0 * PlayerController.PIXEL_SIZE

## 出招表的列号：敌人是 架势 / 蓄力 / 劈出 / 收招；主角第 0 列是拔剑，第 1 列才是架势
## 被震倒的样子（<精灵名>_hurt_sheet.png）：拄剑跪地、跌坐捂胸、抬臂挡风、跪地咳嗽；上一行朝右，下一行朝左
const HURT_POSES := ["kneel", "sprawl", "brace", "cough"]
const POSE_COL_ENEMY := {"guard": 0, "windup": 1, "slash": 2, "recover": 3}
const POSE_COL_HERO := {"guard": 1, "windup": 0, "slash": 2, "recover": 3}

var actor_id: String = ""
var def: Dictionary = {}
var player: PlayerController = null
var home: Vector3 = Vector3.ZERO
var home_row: int = 0
var row: int = 0
var pose: String = "idle"
var talking: bool = false
var moving: bool = false
var running: bool = false

var _art_sheet: String = ""
var _art_col: int = 0
var _anim_t: float = 0.0
var _flash_t: float = 0.0
var _emote_t: float = 0.0
var _has_talk_cols: bool = false
var _sheet: String = ""
var _tex: Dictionary = {} # walk / combat -> [albedo, normal]
var _quad: QuadMesh
var _mat: ShaderMaterial
var _emote: Sprite3D
var _prone: String = "" # 趴着的图，见 assets_build/102_cuihu_village/story/make_prone.py
var _lying: bool = false
var _cell_h: float = PlayerController.CELL_H # 野兽的格子比人高，data 里写 "cell": [宽, 高]


func setup_enemy(variant: String) -> void:
	var p := BattleUnit.resolve_enemy_sprite_paths(variant)
	_cell_h = float((def.get("cell", [0, PlayerController.CELL_H]) as Array)[1])
	_prone = prone_stem("", variant)
	_tex = {
		"walk": [TextureLoader.load_tex(str(p["walk_sheet"])), TextureLoader.load_tex(str(p["walk_normal"]))],
		"combat": [TextureLoader.load_tex(str(p["combat_sheet"])), TextureLoader.load_tex(str(p["combat_normal"]))],
	}
	_build_sprite()


func setup_npc(sheet: String, normal: String) -> void:
	_tex = {"walk": [TextureLoader.load_tex(sheet), TextureLoader.load_tex(normal)]}
	_tex.merge(BattleUnit.gait_sheets(sheet.get_file().trim_prefix("npc_").trim_suffix("_sheet.png")))
	_prone = prone_stem(sheet)
	if has_hurt_art(sheet):
		var stem := sheet.get_file().trim_suffix("_sheet.png")
		_tex["hurt"] = [TextureLoader.load_tex(stem + "_hurt_sheet.png"), TextureLoader.load_tex(stem + "_hurt_normal.png")]
	_has_talk_cols = true
	_build_sprite()


## 有走路和出招图的人（data 里写 "moves"）：站着说话用 NPC 表，迈步和动手换成战斗那两张
func add_moves(variant: String) -> void:
	var p := BattleUnit.resolve_enemy_sprite_paths(variant)
	if _prone == "":
		_prone = prone_stem("", variant)
	if not variant.begins_with("npc_"): # NPC 表的后两列是说话，不是迈步
		_tex["step"] = [TextureLoader.load_tex(str(p["walk_sheet"])), TextureLoader.load_tex(str(p["walk_normal"]))]
	_tex["combat"] = [TextureLoader.load_tex(str(p["combat_sheet"])), TextureLoader.load_tex(str(p["combat_normal"]))]
	_tex.merge(BattleUnit.gait_sheets(variant)) # 有 12 帧走跑的人另加 gait 和 run


func setup_player(p: PlayerController) -> void:
	player = p
	_prone = prone_stem("swordsman_sheet.png")
	_mat = p.sprite_mat


func has_combat_pose() -> bool:
	return player != null or _tex.has("combat")


func _build_sprite() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/pixel_sprite_normal.gdshader") as Shader
	_mat.set_shader_parameter("grid_size", Vector2(4.0, 4.0))
	_mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
	_mat.set_shader_parameter("normal_depth", 1.05)
	_mat.set_shader_parameter("roughness_val", 0.85)
	_mat.set_shader_parameter("specular_val", 0.12)
	SpriteBreath.enable(_mat)
	_quad = QuadMesh.new()
	var mi := MeshInstance3D.new()
	mi.name = "Sprite"
	mi.mesh = _quad
	mi.material_override = _mat
	mi.position = Vector3(0.0, _stand_y(), 0.0)
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(mi)
	apply()


# ------------------------------------------------------------------ 位置和朝向

func get_pos() -> Vector3:
	return player.position if player != null else position


func set_pos(p: Vector3) -> void:
	if player != null:
		player.position = p
	else:
		position = p


func face_dir(v: Vector2) -> void:
	if v.length_squared() > 0.0001:
		row = WorldRouter._facing_vec_to_row(v)
		apply()


func face_point(p: Vector3) -> void:
	var here := get_pos()
	face_dir(Vector2(p.x - here.x, p.z - here.z))


func reset_home() -> void:
	set_pos(home)
	row = home_row
	pose = str(def.get("pose", "idle"))
	moving = false
	talking = false
	visible = true
	hide_emote()
	apply()


# ------------------------------------------------------------------ 动作

func set_pose(p: String) -> void:
	pose = p
	apply()


## 打一套武功时由 ArtShow 一拍一拍指定画哪张
func show_art(sheet: String, col: int) -> void:
	pose = "art"
	moving = false
	_art_sheet = sheet
	_art_col = col
	apply()


func visible_sprite(on: bool) -> void:
	if player != null:
		player.sprite_mesh.visible = on
	else:
		(get_node("Sprite") as Node3D).visible = on


## 有自己出招图的 NPC：stem 是精灵名去掉后缀，例如 npc_wudang_song；师姐和清虚的出招图记在 enemy_ 名下
func add_art_sheets(stem: String) -> void:
	var walk := stem.replace("npc_", "enemy_") + "_walk"
	if ResourceLoader.exists("res://assets/textures/%s_sheet.png" % walk):
		_tex["step"] = [TextureLoader.load_tex(walk + "_sheet.png"), TextureLoader.load_tex(walk + "_normal.png")]
	_tex.merge(BattleUnit.gait_sheets(stem.trim_prefix("npc_")))
	for k: String in ["combat", "palm", "sweep"]:
		for s: String in [stem, stem.replace("npc_", "enemy_")]:
			var file := "%s_%s_sheet.png" % [s, k]
			if not _tex.has("art_" + k) and ResourceLoader.exists("res://assets/textures/" + file):
				_tex["art_" + k] = [TextureLoader.load_tex(file), TextureLoader.load_tex("%s_%s_normal.png" % [s, k])]


func flash() -> void:
	_flash_t = FLASH_SEC
	_mat.set_shader_parameter("hit_flash", 1.0)


## 头顶在哪（气泡指着这里）；趴着的人头在一侧、离地很近
func head_top() -> Vector3:
	if _lying:
		return Vector3(0.45 if row == 2 else -0.45, 0.62, 0.0)
	return Vector3(0.0, float(def.get("height", DEFAULT_HEIGHT)), 0.0)


func show_emote(kind: String, sec: float) -> void:
	if _emote == null:
		_emote = Sprite3D.new()
		_emote.name = "Emote"
		_emote.texture = TextureLoader.load_tex("emote_bubbles.png")
		_emote.region_enabled = true
		_emote.pixel_size = PlayerController.PIXEL_SIZE
		_emote.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_emote.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_emote.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD # 写深度，免得被景深按背后的远景虚掉
		_emote.shaded = false
		_emote.layers = WaterSystem.LAYER_MAIN_ONLY
		(player if player != null else self).add_child(_emote)
	_emote.region_rect = Rect2(EMOTES.find(kind) * EMOTE_CELL, 0, EMOTE_CELL, EMOTE_CELL)
	_emote.position = head_top() + Vector3(0.0, EMOTE_CELL * 0.5 * PlayerController.PIXEL_SIZE + 0.05, 0.05)
	_emote.visible = true
	_emote_t = sec


func hide_emote() -> void:
	_emote_t = 0.0
	if _emote != null:
		_emote.visible = false


func is_emoting() -> bool:
	return _emote != null and _emote.visible


## 主角身上挂过气泡，演出收场时要摘掉
func dispose_emote() -> void:
	if _emote != null and is_instance_valid(_emote):
		_emote.get_parent().remove_child(_emote)
		_emote.free()
	_emote = null


func advance(delta: float) -> void:
	_anim_t += delta
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0:
			_mat.set_shader_parameter("hit_flash", 0.0)
	if _emote_t > 0.0:
		_emote_t -= delta
		if _emote_t <= 0.0:
			hide_emote()
	apply()


## 趴着的图叫什么：先按精灵表找，再按战斗精灵找；都没有就是空的，这个人不能演倒地
static func prone_stem(sheet: String, variant: String = "") -> String:
	var stems: Array[String] = [sheet.get_file().trim_suffix("_sheet.png").trim_suffix("_walk")]
	if variant != "":
		stems.append(str(BattleUnit.resolve_enemy_sprite_paths(variant)["walk_sheet"]).get_file().trim_suffix("_sheet.png").trim_suffix("_walk"))
	for s in stems:
		if s != "" and ["sheet", "normal"].all(func(k: String) -> bool: return ResourceLoader.exists("res://assets/textures/%s_prone_%s.png" % [s, k])):
			return s + "_prone"
	return ""


static func has_hurt_art(sheet: String) -> bool:
	return ResourceLoader.exists("res://assets/textures/%s_hurt_sheet.png" % sheet.get_file().trim_suffix("_sheet.png"))


func has_prone_art() -> bool:
	return _prone != ""


## 站着的图中心离地多高；大野兽一格更高
func _stand_y() -> float:
	return (_cell_h * 0.5 - PlayerController.CELL_H * 0.5 + PlayerController.FEET_OFFSET_PX) * PlayerController.PIXEL_SIZE


## 趴在地上，脸朝下：换成专门画的那张，不是把站着的图转过来。往前扑倒，头朝着对面那个人
func _lay(on: bool) -> void:
	if on == _lying:
		return
	if on and _prone == "":
		push_error("%s 没有趴着的图，不能演倒地" % actor_id)
		return
	_lying = on
	if not on:
		if player != null:
			player._apply_sheet(player.active_sheet, true) # 图、大小、高度都还回去
			player._apply_frame()
		else:
			(get_node("Sprite") as Node3D).position.y = _stand_y()
			_sheet = "" # 下面重新挂站着的图
		return
	var mesh: MeshInstance3D = player.sprite_mesh if player != null else get_node("Sprite") as MeshInstance3D
	_mat.set_shader_parameter("albedo_tex", TextureLoader.load_tex(_prone + "_sheet.png"))
	_mat.set_shader_parameter("normal_tex", TextureLoader.load_tex(_prone + "_normal.png"))
	_mat.set_shader_parameter("grid_size", PRONE_GRID)
	(mesh.mesh as QuadMesh).size = PRONE_CELL * PlayerController.PIXEL_SIZE
	mesh.position.y = PRONE_Y


## 演出收场：主角身上临时改过的都还回去
func clear_flash() -> void:
	_lay(false)
	_flash_t = 0.0
	if _mat != null:
		_mat.set_shader_parameter("hit_flash", 0.0)


func apply() -> void:
	var down := pose == "down" and not moving
	var sheet := "walk"
	var col := 0
	if moving:
		if player != null or _tex.has("gait"): # 主角和师姐一轮 12 帧，别人还是 4 帧
			col = PlayerController.gait_col(_anim_t * (PlayerController.RUN_FPS if running else PlayerController.WALK_FPS), running or player == null)
		else:
			col = int(_anim_t * (RUN_FPS if running else WALK_FPS)) % 4
		if _tex.has("gait"):
			sheet = "run" if running and _tex.has("run") else "gait"
		elif _tex.has("step"):
			sheet = "step"
		elif _has_talk_cols:
			col %= 2 # 这类 NPC 的后两列是说话动作，不是迈步
		elif running and player != null:
			sheet = "run"
	elif pose == "art":
		sheet = _art_sheet
		col = _art_col
		if player == null and not (sheet == "run" and _tex.has("run")): # 师姐的轻功用自己的跑步图；别人只有掌法、剑法和六帧的扫，借最接近的
			var act := _art_col # 四列里 1、2 是出手
			if ArtShow.SWORD_TO_COMBAT.has(sheet):
				var own := ArtShow.sword_for_others(sheet, col, _tex.has("art_sweep"))
				sheet = own[0]
				col = own[1]
				act = col
			if sheet != "art_sweep":
				if ArtShow.PALM_COLS.has(sheet):
					col = ArtShow.PALM_COLS[sheet][col]
				col = col % 4
				sheet = "art_combat" if sheet == "combat" and _tex.has("art_combat") else "art_palm"
			if _art_sheet == "walk" or not _tex.has(sheet):
				sheet = "walk"
				col = 3 if _has_talk_cols and _art_sheet != "walk" and act in [1, 2] else 0
	elif pose == "sit" and player != null: # 盘腿吐纳
		sheet = "channel"
		col = int(_anim_t * 4.0) % 4
	elif pose in HURT_POSES and _tex.has("hurt"):
		sheet = "hurt"
		col = HURT_POSES.find(pose)
	elif not pose in ["idle", "down", "sit"] and has_combat_pose():
		sheet = "combat"
		col = int((POSE_COL_HERO if player != null else POSE_COL_ENEMY).get(pose, 0))
	elif _has_talk_cols:
		col = 2 + int(_anim_t * TALK_FPS) % 2 if talking else 0

	if player == null and _quad == null:
		return
	if player == null:
		_lay(down)
	if player != null:
		var st := PlayerController.State.IDLE
		if moving:
			st = PlayerController.State.RUN if running else PlayerController.State.WALK
		elif down or pose == "art" or sheet == "combat" and pose != "guard": # 出招时不呼吸
			st = PlayerController.State.SKILL_SLASH
		if not down:
			_lay(false)
		player.set_action_pose(sheet, player.position, row, col, st, false)
		if down:
			_lying = _lying and _mat.get_shader_parameter("grid_size") == PRONE_GRID # 趴着时放下药箱会换回站着的图
			_lay(true)
			_mat.set_shader_parameter("frame_coords", Vector2(0.0, 0.0 if row == 2 else 1.0))
		return
	SpriteBreath.set_amount(_mat, 1.0 if not moving and not pose in ["art", "down"] and (sheet != "combat" or pose == "guard") else 0.0)
	if down:
		_mat.set_shader_parameter("frame_coords", Vector2(0.0, 0.0 if row == 2 else 1.0))
		return
	if sheet != _sheet:
		_sheet = sheet
		var pair: Array = _tex[sheet]
		_mat.set_shader_parameter("albedo_tex", pair[0])
		_mat.set_shader_parameter("normal_tex", pair[1])
		var cols := PlayerController.GAIT_FRAMES if sheet in ["gait", "run"] else PlayerController.SWORD_COLS if sheet == "art_sweep" else 4
		_mat.set_shader_parameter("grid_size", Vector2(float(cols), 2.0 if sheet == "hurt" else 4.0))
		_quad.size = Vector2((pair[0] as Texture2D).get_width() / float(cols), _cell_h) * PlayerController.PIXEL_SIZE
	_mat.set_shader_parameter("frame_coords", Vector2(float(col), float(row) if sheet != "hurt" else (1.0 if row == 1 else 0.0)))
