class_name SolidPersonVerify
extends RefCounted
## 门禁共用：从四面朝每个人走过去，返回能穿过去的（空的就是都实心）


static func ghosts(main_node: Node, people: Array[Node3D]) -> Array[String]:
	var player: PlayerController = main_node.get("player")
	var saves: SaveManager = main_node.get("save_manager")
	var tree := main_node.get_tree()
	var out: Array[String] = []
	for person in people:
		var sides := 0
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var from := person.position - Vector3(d.x, 0.0, d.y) * 0.9
			if not saves.can_stand_at(from):
				continue
			sides += 1
			player.set_pose(from, 0, 0)
			await tree.physics_frame
			await tree.physics_frame
			player.use_forced_input = true
			player.forced_input = d
			var nearest := 9.0
			for _i in range(30):
				await tree.physics_frame
				nearest = minf(nearest, Vector2(player.position.x - person.position.x, player.position.z - person.position.z).length())
			player.forced_input = Vector2.ZERO
			player.use_forced_input = false
			if nearest < 0.44:
				out.append("%s %s %.2f" % [person.name, d, nearest])
		if sides == 0:
			out.append("%s 四面都站不了人" % person.name)
	return out
