class_name WudangRoomsVerify
extends RefCounted

## 看板 #75 #76 无头门禁：--verify-wudang-rooms
## 大殿和弟子房：从外面走进去、陈设齐全、像素密度、碰撞、镜头不被挡、走出门回到原处、不漏节点。


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[WUDANG_ROOMS_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[WUDANG_ROOMS_FAIL] %s %s" % [label, detail])
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	check.call(router.validate_data().is_empty(), "regions_json_valid", str(router.validate_data()))
	var children := main_node.get_child_count()

	for room: Dictionary in [
		{
			"id": "S05_wudang_hall", "outside": "S05_wudang_mountain", "spawn": "from_mountain_gate", "auto": true,
			"walk": [Vector3(0.0, 2.3, -12.4), Vector2(0.0, -1.0), 60], "back_at": Vector3(0.0, 2.3, -12.8), "exit_from": Vector3(0.0, 0.0, 4.2), "door_x": 1.7,
			"parts": ["WH_Shell", "WH_Altar", "WH_Statue", "WH_Shrine", "WH_Table", "WH_Censer", "WH_Bell", "WH_Drum", "WH_Pillar_3", "WH_Candles_3", "WH_Cushion_12"],
			"push": [
				["censer", Vector3(0.0, 0.0, 1.0), Vector2(0.0, -1.0), "z", -0.55], ["altar", Vector3(4.0, 0.0, -2.6), Vector2(0.0, -1.0), "z", -4.0],
				["pillar", Vector3(5.6, 0.0, 3.4), Vector2(0.0, -1.0), "z", 2.25], ["books", Vector3(9.0, 0.0, -0.6), Vector2(1.0, 0.0), "-x", 10.15], ["sill", Vector3(6.0, 0.0, 4.4), Vector2(0.0, 1.0), "-z", 5.38],
			],
		},
		{
			"id": "S05_wudang_dorm", "outside": "S05_wudang_mountain", "spawn": "from_moon_gate", "auto": false,
			"walk": [RegionWudangBack.AT + Vector3(-6.8, 0.04, -1.8), Vector2(0.0, -1.0), 12], "back_at": RegionWudangBack.AT + Vector3(-6.8, 0.04, -2.0), "exit_from": Vector3(0.0, 0.0, 2.6), "door_x": 1.0,
			"parts": ["WD_Shell", "WD_Bed", "WD_Bedding_5", "WD_Chest_1", "WD_SwordRack", "WD_Desk", "WD_Basin", "WD_Robes", "WD_Brazier", "WD_LampStand_1"],
			"push": [
				["bed", Vector3(0.0, 0.0, -0.6), Vector2(0.0, -1.0), "z", -1.75], ["desk", Vector3(4.6, 0.0, -1.6), Vector2(0.0, 1.0), "-z", -1.0],
				["chest", Vector3(-3.6, 0.0, -0.2), Vector2(-1.0, 0.0), "x", -4.65], ["brazier", Vector3(1.2, 0.0, 2.0), Vector2(0.0, -1.0), "z", 0.9], ["wall_e", Vector3(4.4, 0.0, 2.8), Vector2(1.0, 0.0), "-x", 5.75],
			],
		},
	]:
		var id: String = room["id"]
		router.travel_to(room["outside"], room["spawn"], true)
		for _i in range(5):
			await tree.physics_frame
		await main_node._push_direction(room["walk"][0], room["walk"][1], room["walk"][2])
		if not bool(room["auto"]):
			var door := router.get_nearby_portal(player.position)
			check.call(str(door.get("target_region", "")) == id, id + "_door_prompt", str(door.get("interact_prompt", "")))
			router.interact_portal(door)
		await WudangAlchemyVerify._settle(tree, router)
		for _i in range(20):
			await tree.physics_frame
		check.call(router.current_region_id == id and not router.is_transition_busy(), id + "_entered", router.current_region_id)
		var region := router.active_region_node as InteriorRoom
		if region == null:
			continue
		var missing: Array[String] = []
		for part: String in room["parts"]:
			if region.find_child(part, true, false) == null:
				missing.append(part)
		check.call(missing.is_empty(), id + "_furnished", str(missing))
		if id == "S05_wudang_dorm":
			for bx: float in [-4.2, 0.0, 4.2]: # 通铺两头也能睡
				var bed := router.get_nearby_region_point(Vector3(bx, 0.0, -1.5))
				check.call(str(bed.get("id", "")) == "disciple_dorm" and str(bed.get("prompt", "")).contains("睡到明日"), "bed_point_at_%.1f" % bx, str(bed))
		else:
			# 烛架、柱子为了不挡侠客而隐去时，烛火和长幡跟着隐去
			for host: String in ["WH_Candles_0", "WH_Candles_1", "WH_Candles_2", "WH_Candles_3", "WH_Pillar_0", "WH_Pillar_1"]:
				var hung := region.find_child(host, true, false).get_children().filter(func(n: Node) -> bool: return String(n.name).contains("Flame") or String(n.name).contains("WH_Banner"))
				region.get_occluder_fader().set_blocked({host: true}, true)
				check.call(hung.size() >= (18 if host.contains("Candles") else 1) and hung.all(func(n: Node) -> bool: return not (n as Node3D).is_visible_in_tree()), "nothing_left_hanging_" + host, "%d" % hung.size())
			check.call(region.find_child("HallRoom", true, false).get_children().all(func(n: Node) -> bool: return not String(n.name).begins_with("Flame")), "no_loose_flames")
			region.get_occluder_fader().restore_all()
		var density := PixelDensityAudit.collect(region)
		var off: Array[String] = []
		for k: Variant in density.keys():
			var ratio := float((density[k] as Dictionary)["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
			if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
				off.append("%s %.2fx" % [k, ratio])
		check.call(density.size() >= 6 and off.is_empty() and main_node._count_linear_filtered_world_mats(region) == 0, id + "_pixel_density", "mats=%d off=%s" % [density.size(), off])
		for c: Array in room["push"]:
			var e: Vector3 = await main_node._push_direction(c[1], c[2], 70)
			var v := e.z if String(c[3]).ends_with("z") else e.x
			check.call((v <= float(c[4]) if String(c[3]).begins_with("-") else v >= float(c[4])) and e.y > -0.2, "%s_blocked_%s" % [id, c[0]], str(e))
		# 镜头：会淡出的件先按侠客位置淡出，再看还有没有东西挡着
		region.set_process(false)
		var solid: Array[Dictionary] = []
		for mi in region.find_children("*", "MeshInstance3D", true, false):
			var nm := String(mi.name) + String(mi.get_parent().name)
			if nm.contains("Shell") or nm.contains("Kit") or nm.contains("Flame") or nm.contains("Reader") or nm.contains("Coals") or nm.contains("LampCore"):
				continue
			var se := OccluderFader.build_entry(mi.name, mi as Node3D)
			if not se.is_empty():
				solid.append(se)
		if id == "S05_wudang_hall": # 掌教也是实心的
			var people: Array[Node3D] = []
			for e: Dictionary in main_node.dialogue_quest_manager.active_npc_entries:
				people.append(e["node"])
			var ghosts := await SolidPersonVerify.ghosts(main_node, people)
			check.call(not people.is_empty() and ghosts.is_empty(), "hall_people_are_solid", "%d, %s" % [people.size(), ghosts])
		var spots := 0
		var hidden: Array[String] = []
		for gx in range(-10, 11):
			for gz in range(-7, 6):
				var gy: float = player.walkable_height_provider.call(Vector2(gx, gz))
				if gy < -900.0 or not main_node.save_manager.can_stand_at(Vector3(gx, gy, gz)):
					continue
				spots += 1
				var hero := Vector3(gx, gy, gz)
				var cam: Vector3 = main_node.follow_pose_at(0, hero)["pos"]
				region.sync_camera_occlusion(cam, hero)
				var d := hero + Vector3(0.0, 1.0, 0.0) - cam
				for se: Dictionary in solid:
					if (se["node"] as Node3D).is_visible_in_tree() and OccluderFader.ray_hits_entry(cam, d.normalized(), d.length(), se):
						hidden.append("%d,%d:%s" % [gx, gz, se["id"]])
						break
		check.call(spots > 25 and hidden.size() <= 4, id + "_hero_visible", "spots=%d hidden=%s" % [spots, hidden])
		region.get_occluder_fader().restore_all()
		region.set_process(true)
		for x: float in [-float(room["door_x"]), 0.0, float(room["door_x"])]: # 门洞两边也走得出去
			if router.current_region_id != id:
				router.travel_to(id, "from_yard", true)
				for _i in range(5):
					await tree.physics_frame
			await main_node._push_direction((room["exit_from"] as Vector3) + Vector3(x, 0.0, 0.0), Vector2(0.0, 1.0), 60)
			await WudangAlchemyVerify._settle(tree, router)
			for _i in range(20):
				await tree.physics_frame
			check.call(router.current_region_id == room["outside"] and player.position.distance_to(room["back_at"]) < 1.0, "%s_exit_returns_%.1f" % [id, x], "%s %s" % [router.current_region_id, player.position])
	router.travel_to("T01_watertown_proto", "from_wudang", true)
	await tree.physics_frame
	await tree.process_frame
	check.call(main_node.get_child_count() == children and main_node.atmosphere_system.region_world_materials == main_node.village_mats["world_materials"], "no_leak_after_round_trip", "%d -> %d" % [children, main_node.get_child_count()])
	if fails.is_empty():
		print("[WUDANG_ROOMS_VERIFY_PASS] All %d wudang room checks passed!" % passed[0])
	else:
		print("[WUDANG_ROOMS_VERIFY_FAIL] %d failed: %s" % [fails.size(), fails])
	tree.quit(0 if fails.is_empty() else 1)
