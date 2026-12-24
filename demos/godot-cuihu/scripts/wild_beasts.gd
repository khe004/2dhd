class_name WildBeasts
extends Node3D

## 野外遭遇的野兽站在地图上（任务 #87）：world_regions.json 里遭遇触发点写了 actors 的，进地图就按遭遇表的精灵摆出来，
## 走近按键开打；当天打赢就不见了，隔天再来。站着的野兽有一小圈碰撞，人不会从身上穿过去。

const BODY_RADIUS := 0.55

var _router: WorldRouter
var _packs: Array[Dictionary] = [] # {"def", "node"}


func setup(router: WorldRouter, defs: Array[Dictionary], ground: Callable) -> void:
	name = "WildBeasts"
	_router = router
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


func _process(_delta: float) -> void:
	refresh()


func _make_beast(unit: Dictionary, pos: Vector3, row: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Beast_" + str(unit["id"])
	body.position = pos
	body.collision_layer = CollisionBuilder.LAYER_LOWER
	body.collision_mask = 0
	var cell := Vector2(float(unit["sheet_cell"][0]), float(unit["sheet_cell"][1]))
	var sprite := HuntAmbushActors.make_sprite(BattleUnit.resolve_enemy_sprite_paths(str(unit["sprite"])), row, cell)
	body.add_child(sprite)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = BODY_RADIUS
	cyl.height = 2.0
	cs.shape = cyl
	cs.position.y = 1.0
	body.add_child(cs)
	return body
