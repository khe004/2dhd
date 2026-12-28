class_name WildBeasts
extends Node3D

## 野外遭遇的野兽站在地图上（任务 #87）：world_regions.json 里遭遇触发点写了 actors 的，进地图就按遭遇表的精灵摆出来，
## 走近按键开打；当天打赢就不见了，隔天再来。站着的野兽有一小圈碰撞，人不会从身上穿过去。

const BODY_RADIUS := 0.55
const PACE_M := 0.55 # 狼和老虎偶尔来回踱几步，离原地最远多少（米）
const PACE_SPEED := 0.55
const PACE_FPS := 5.0
const PACE_KEEP_OFF := 1.5 # 人离这么近就站住盯着，不踱步
const PACE_REST := Vector2(2.5, 7.0)

var _router: WorldRouter
var _ground: Callable
var _packs: Array[Dictionary] = [] # {"def", "node"}
var _pacers: Array[Dictionary] = [] # {"body", "mat", "home", "row", "to", "rest", "step"}
var _rng := RandomNumberGenerator.new()


func setup(router: WorldRouter, defs: Array[Dictionary], ground: Callable) -> void:
	name = "WildBeasts"
	add_to_group("idle_figures") # 写了 "empty" 的演出把狼也收起来，不然挡在镜头前面
	_router = router
	_ground = ground
	for ed: Dictionary in defs:
		var actors: Array = ed.get("actors", [])
		if actors.is_empty():
			continue
		var units: Array = EnemyAI.get_encounter(str(ed["encounter_id"])).get("units", [])
		var pack := Node3D.new()
		pack.name = "Beasts_" + str(ed["encounter_id"])
		add_child(pack)
		for a: Dictionary in actors:
			var at := Vector2(float(a["pos"][0]), float(a["pos"][1]))
			var y := float(ground.call(at)) if ground.is_valid() else float(ed["pos"][1])
			pack.add_child(_make_beast(units[int(a["unit"])], Vector3(at.x, y, at.y), int(a["row"])))
		_packs.append({"def": ed, "node": pack})
	refresh(true)


## 打完、过夜之后重新看一遍谁还在。now：碰撞当场改好（切地图、读档马上要判断人能不能站在这儿）
func refresh(now: bool = false) -> void:
	for p: Dictionary in _packs:
		var here := _router.is_encounter_present(p["def"])
		var node := p["node"] as Node3D
		node.visible = here
		here = here and visible # 演出里整群收起来时不挡路，演完按隔天回来那样等人走开
		for b: StaticBody3D in node.get_children():
			var cs := b.get_child(1) as CollisionShape3D
			var off := not here
			if here and cs.disabled: # 隔天回来时人正好站在这儿：等人走开再有碰撞，免得卡住
				var gap := b.position - _router.player.position
				off = Vector2(gap.x, gap.z).length() < BODY_RADIUS + 0.5
			if now:
				cs.disabled = off
			elif cs.disabled != off:
				cs.set_deferred("disabled", off)


func _process(delta: float) -> void:
	refresh()
	for p: Dictionary in _pacers:
		_pace(p, delta)


## 歇一阵，横着踱到原地附近另一处，再歇。碰撞跟着身子走；人靠近就停下
func _pace(p: Dictionary, delta: float) -> void:
	var body := p["body"] as StaticBody3D
	if not body.is_visible_in_tree():
		return
	var mat := p["mat"] as ShaderMaterial
	var gap := _router.player.position - body.position
	var near := Vector2(gap.x, gap.z).length() < PACE_KEEP_OFF
	p["rest"] = float(p["rest"]) - delta
	if near or float(p["rest"]) > 0.0:
		if float(p["step"]) > 0.0:
			p["step"] = 0.0
			mat.set_shader_parameter("frame_coords", Vector2(0.0, float(p["row"])))
			SpriteBreath.set_amount(mat, 1.0)
		return
	if float(p["step"]) == 0.0:
		var home := p["home"] as Vector3
		# 往离得远的那头走，免得只挪一点点
		var side := -signf(body.position.x - home.x) if absf(body.position.x - home.x) > 0.1 else (1.0 if _rng.randf() < 0.5 else -1.0)
		p["to"] = home.x + side * _rng.randf_range(0.5, 1.0) * PACE_M
		p["row"] = 2 if float(p["to"]) > body.position.x else 1
		SpriteBreath.set_amount(mat, 0.0)
	p["step"] = float(p["step"]) + delta
	body.position.x = move_toward(body.position.x, float(p["to"]), PACE_SPEED * delta)
	if _ground.is_valid():
		body.position.y = float(_ground.call(Vector2(body.position.x, body.position.z)))
	mat.set_shader_parameter("frame_coords", Vector2(float(int(float(p["step"]) * PACE_FPS) % 4), float(p["row"])))
	if is_equal_approx(body.position.x, float(p["to"])):
		p["rest"] = _rng.randf_range(PACE_REST.x, PACE_REST.y)


func _make_beast(unit: Dictionary, pos: Vector3, row: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Beast_" + str(unit["id"])
	body.position = pos
	body.collision_layer = CollisionBuilder.LAYER_LOWER
	body.collision_mask = 0
	var cell := Vector2(float(unit["sheet_cell"][0]), float(unit["sheet_cell"][1]))
	var sprite := HuntAmbushActors.make_sprite(BattleUnit.resolve_enemy_sprite_paths(str(unit["sprite"])), row, cell)
	body.add_child(sprite)
	var mat := sprite.material_override as ShaderMaterial
	SpriteBreath.enable_beast(mat, unit)
	if not str(unit["sprite"]).ends_with("python"): # 蛇盘着不走，只晃脖子
		_pacers.append({"body": body, "mat": mat, "home": pos, "row": row, "to": pos.x, "rest": _rng.randf_range(0.5, PACE_REST.y), "step": 0.0})
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = BODY_RADIUS
	cyl.height = 2.0
	cs.shape = cyl
	cs.position.y = 1.0
	body.add_child(cs)
	return body
