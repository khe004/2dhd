class_name SolidPersonVerify
extends RefCounted
## 门禁共用：从四面朝每个人走过去，返回能穿过去的、和四面都没碰着的（空的就是都实心）


static func ghosts(main_node: Node, people: Array[Node3D]) -> Array[String]:
	var player: PlayerController = main_node.get("player")
	var saves: SaveManager = main_node.get("save_manager")
	var tree := main_node.get_tree()
	var out: Array[String] = []
	for person in people:
		var touched := 0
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
			player.forced_input = Vector2.ZERO
			player.use_forced_input = false
			if nearest < 0.44:
				out.append("%s %s %.2f" % [person.name, d, nearest])
			elif nearest < SolidPerson.RADIUS * 2.0 + 0.08:
				touched += 1
		if touched == 0:
			out.append("%s 没有一面真的碰着" % person.name)
	return out


## 试房子和街道通不通的时候先把路人收起来，免得正好有人挡在路上
static func set_street_people(city: RegionLuoyangCity, shown: bool) -> void:
	(city.town_ambient.get_node("Pedestrians") as Node3D).visible = shown
