class_name SolidPersonVerify
extends RefCounted
## 门禁共用：从四面朝每个人走过去，返回能穿过去的、和四面都没碰着的（空的就是都实心）


static func ghosts(main_node: Node, people: Array[Node3D]) -> Array[String]:
	var player: PlayerController = main_node.get("player")
	var saves: SaveManager = main_node.get("save_manager")
	var tree := main_node.get_tree()
	var out: Array[String] = []
	if player.controls_locked:
		return ["主角被锁着，走不了"]
	for person in people:
		var touched := 0
		var tried := 0
		var moved := 0.0
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var at := person.global_position # 街上的人会走动，每一面都重新看他在哪
			var from := at - Vector3(d.x, 0.0, d.y) * 0.9
			if not saves.can_stand_at(from):
				continue
			player.set_pose(from, 0, 0)
			await tree.physics_frame
			await tree.physics_frame
			player.use_forced_input = true
			player.forced_input = d
			var nearest := 9.0
			for _i in range(30):
				await tree.physics_frame
				nearest = minf(nearest, Vector2(player.position.x - person.global_position.x, player.position.z - person.global_position.z).length())
			tried += 1
			moved = maxf(moved, Vector2(player.position.x - from.x, player.position.z - from.z).length())
			player.forced_input = Vector2.ZERO
			player.use_forced_input = false
			if nearest < 0.44:
				out.append("%s %s %.2f" % [person.name, d, nearest])
			elif nearest < SolidPerson.RADIUS * 2.0 + 0.08:
				touched += 1
		if tried > 0 and moved < 0.05:
			out.append("%s 跟前主角一步没走动" % person.name)
		elif touched == 0 and not await _ray_hits(tree, player, person): # 四周是水和石头、走不到跟前的，打射线看身子在不在
			out.append("%s 没有一面真的碰着" % person.name)
	return out


## 主角让到一边，朝这个人打水平射线：用主角站在他那儿时的碰撞层，碰到的得是他自己、而且够粗
static func _ray_hits(tree: SceneTree, player: PlayerController, person: Node3D) -> bool:
	var at := person.global_position
	player.set_pose(at + Vector3(0.9, 0.0, 0.0), 0, 0)
	await tree.physics_frame
	await tree.physics_frame
	var upper := player.t01_native_interacts_enabled and PlayerController.on_teahouse_floor(at)
	var mask := CollisionBuilder.LAYER_UPPER if upper else CollisionBuilder.LAYER_LOWER
	var mid := at + Vector3(0.0, 0.6, 0.0)
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var q := PhysicsRayQueryParameters3D.create(mid + side * 0.6, mid, mask, [player.get_rid()])
		var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			continue
		var body := hit["collider"] as Node
		if person.is_ancestor_of(body) and body.is_in_group(SolidPerson.GROUP) and (hit["position"] as Vector3).distance_to(mid) >= SolidPerson.RADIUS - 0.02:
			return true
	return false


## 试房子和街道通不通的时候先把路人收起来，免得正好有人挡在路上
static func set_street_people(city: RegionLuoyangCity, shown: bool) -> void:
	(city.town_ambient.get_node("Pedestrians") as Node3D).visible = shown
