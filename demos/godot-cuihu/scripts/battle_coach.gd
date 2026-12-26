class_name BattleCoach
extends Node
## 场边指点的人（遭遇表的 coach）：周铁拳站在棋盘外头，教头一回真打的主角先运功、再绕后。
## 只在主角的回合开口，不拦操作；主角不照做也照样打。
## 要绕后得先有机会：他喊一嗓子，对手扭头看他，背后那一格就亮出来。

const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)] # 先往他站的北边扭
const BREATH := "qi_channel"
const RANK: Array[String] = ["", "FRONT", "SIDE", "BACK"]

var bm: BattleManager
var person: BattleUnit = null
var bubble: Control = null
var back_cell := BattleGrid.INVALID_CELL # 正亮着的那一格

var _cfg: Dictionary = {}
var _taught_back := false
var _breathed := false
var _breath_asks := 0 # 没照做就再提一回，不唠叨
var _spot: MeshInstance3D = null
var _plate: Panel
var _name_lbl: Label
var _text_lbl: Label
var _hint_lbl: Label
var _t := 0.0


func setup(p_bm: BattleManager) -> void:
	bm = p_bm
	bm.battle_restarted.connect(_on_restarted)
	bm.battle_closed.connect(_drop)
	bm.hero_turn_began.connect(_on_hero_turn)
	bm.hero_turn_ended.connect(_on_hero_done)


func _on_restarted() -> void:
	_drop()
	_cfg = EnemyAI.get_encounter(bm.current_encounter).get("coach", {})
	_taught_back = false
	_breathed = false
	_breath_asks = 0
	if _cfg.is_empty():
		return
	person = BattleUnit.new()
	person.name = "BattleCoachPerson"
	bm.units_root.add_child(person)
	person.setup_bandit(_cfg["person"])
	_build_bubble()


func _drop() -> void:
	if is_instance_valid(person):
		person.queue_free()
	person = null
	if is_instance_valid(bubble):
		bubble.queue_free()
	bubble = null
	_clear_spot()


func _on_hero_turn() -> void:
	if person == null:
		return
	_clear_spot()
	if not _breathed and bm.is_skill_learned(5) and bm.skill_cooldowns[5] == 0 and _breath_asks < 2:
		_breath_asks += 1
		say("breathe")
		return
	if _taught_back:
		hide_bubble()
		return
	for foe in bm.get_foes(bm.hero):
		if foe.grid_cell - foe.facing_dir == bm.hero.grid_cell: # 已经在背后了，不用再走
			say("there")
			return
		for look in DIRS:
			var behind := foe.grid_cell - look
			if behind != bm.hero.grid_cell and bm.reachable_cells.has(behind):
				foe.set_facing_dir(look)
				bm.grid.sync_unit_facing_markers(bm.all_units)
				bm.hud.spawn_floating_text(foe.get_head_world_pos(), bm.camera, "？", Color(0.98, 0.84, 0.46), true, false, 2)
				_mark(behind)
				say("flank")
				return
	say("wait")


func _on_hero_done() -> void:
	if person == null:
		return
	_clear_spot()
	if str(bm.last_skill_summary.get("skill_id", "")) == BREATH:
		_breathed = true
		say("breathed")
		return
	var best := "" # 打中好几个时，按最好的那一下说
	for h: Dictionary in bm.last_skill_summary.get("hits", []):
		var rel := str(h["relation"])
		if not bool(h.get("dodged", false)) and RANK.find(rel) > RANK.find(best):
			best = rel
	match best:
		"BACK":
			_taught_back = true
			say("back")
		"SIDE":
			say("side")
		"FRONT":
			say("front")
		_:
			hide_bubble()


func say(key: String) -> void:
	var line: Array = _cfg["lines"][key]
	_text_lbl.text = line[0]
	_hint_lbl.text = line[1] if line.size() > 1 else ""
	# 底板跟着字长短走
	var w := maxf(_text_lbl.get_minimum_size().x, _hint_lbl.get_minimum_size().x) / InkUI.U + 40.0
	InkUI.place(_plate, InkUI.rect(0, 0, maxf(260.0, w), 126.0 if _hint_lbl.text != "" else 90.0))
	bubble.visible = true
	bubble.set_meta("line", key)


func hide_bubble() -> void:
	bubble.visible = false
	bubble.set_meta("line", "")


func _process(delta: float) -> void:
	if person == null:
		return
	_t += delta
	var fighting := bm.phase != BattleManager.Phase.VICTORY and bm.phase != BattleManager.Phase.DEFEAT
	bubble.modulate.a = 1.0 if fighting and not bm.grid.is_cinematic_hidden() and not bm.camera.is_position_behind(person.position) else 0.0
	var head := bm.camera.unproject_position(person.get_head_world_pos())
	bubble.position = Vector2(head.x + 26.0, head.y - 34.0)
	if _spot != null:
		_spot.visible = bm.phase == BattleManager.Phase.PLAYER_TURN
		(_spot.material_override as StandardMaterial3D).albedo_color.a = 0.62 + 0.30 * sin(_t * 5.0)


func _build_bubble() -> void:
	bubble = Control.new()
	bubble.name = "CoachBubble"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bm.hud.root.add_child(bubble)
	_plate = Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(InkUI.INK, 0.88)
	box.border_color = InkUI.FRAME
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	_plate.add_theme_stylebox_override("panel", box)
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(_plate)
	_name_lbl = InkUI.label(bubble, str(_cfg["person"]["name"]), InkUI.rect(18, 6, 200, 36), 27, InkUI.BRIGHT_GOLD, true)
	_text_lbl = InkUI.label(bubble, "", InkUI.rect(18, 42, 490, 38), 27, InkUI.PAPER)
	_hint_lbl = InkUI.label(bubble, "", InkUI.rect(18, 84, 490, 34), 23, Color("9fd0d6"))
	hide_bubble()


func _mark(cell: Vector2i) -> void:
	back_cell = cell
	_spot = MeshInstance3D.new()
	_spot.name = "BackSpot"
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * BattleStage.CELL_SIZE * 0.86
	_spot.mesh = q
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color("f0b63c")
	mat.render_priority = 3
	_spot.material_override = mat
	_spot.layers = WaterSystem.LAYER_MAIN_ONLY
	_spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bm.fx_root.add_child(_spot)
	_spot.position = BattleStage.grid_to_world(cell) + Vector3(0.0, 0.035, 0.0)


func _clear_spot() -> void:
	back_cell = BattleGrid.INVALID_CELL
	if is_instance_valid(_spot):
		_spot.queue_free()
	_spot = null
