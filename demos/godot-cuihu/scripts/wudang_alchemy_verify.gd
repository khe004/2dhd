class_name WudangAlchemyVerify
extends RefCounted

## 看板「武当丹房室内」无头门禁：--verify-wudang-alchemy
## 从后院走进丹房、炼丹交互点和松鹤、脚下高度、碰撞、镜头不被挡、走出门回到廊下、不漏节点。

const REGION := "S05_wudang_alchemy"
const BACK := "S05_wudang_mountain"


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[WUDANG_ALCHEMY_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[WUDANG_ALCHEMY_FAIL] %s %s" % [label, detail])
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	check.call(router.validate_data().is_empty(), "regions_json_valid", str(router.validate_data()))
	var children := main_node.get_child_count()

	# 从后院台地走上廊下，进门
	router.travel_to(BACK, "from_moon_gate", true)
	for _i in range(5):
		await tree.physics_frame
	await main_node._push_direction(RegionWudangBack.AT + Vector3(8.0, 2.2, -10.4), Vector2(0.0, -1.0), 110)
	await _settle(tree, router)
	check.call(router.current_region_id == REGION, "door_leads_inside", router.current_region_id)
	var region := router.active_region_node as RegionWudangAlchemy
	for _i in range(20):
		await tree.physics_frame
	check.call(router.current_region_id == REGION and not router.is_transition_busy(), "arrival_does_not_bounce_back")
	if region == null:
		print("[WUDANG_ALCHEMY_VERIFY_FAIL] region not built")
		tree.quit(1)
		return
	var missing: Array[String] = []
	for ln in ["WA_Shell", "WA_Dais", "WA_Furnace", "WA_Cabinet_1", "WA_Shelf_1", "WA_Bellows", "WA_Desk", "WA_Cushion_2", "WA_LampStand_3", "WA_Stoker", "Embers", "FurnaceSmoke"]:
		if region.find_child(ln, true, false) == null:
			missing.append(ln)
	check.call(missing.is_empty(), "room_furnished", str(missing))

	var density := PixelDensityAudit.collect(region)
	var off: Array[String] = []
	for k: Variant in density.keys():
		var ratio := float((density[k] as Dictionary)["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			off.append("%s %.2fx" % [k, ratio])
	check.call(density.size() >= 6 and off.is_empty() and main_node._count_linear_filtered_world_mats(region) == 0, "pixel_density_and_nearest", "mats=%d off=%s" % [density.size(), off])

	# 丹炉要比大殿门口的香炉高大
	var tall := _height(region.find_child("WA_Furnace", true, false) as Node3D)
	var holder := Node3D.new()
	main_node.add_child(holder)
	var censer := _height(GlbLoader.instantiate_kit_part("wd_taiji.glb", "WT_Censer", holder, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "Censer"))
	main_node.remove_child(holder)
	holder.free()
	check.call(tall > 4.8 and tall > censer * 1.4, "furnace_grander_than_hall_censer", "%.2f / %.2f" % [tall, censer])
	check.call(region.fire_light != null and region.fire_light.light_energy > 2.0 and not atmo.region_env_override.is_empty(), "lit_by_fire")

	# 炼丹交互点搬进屋里，id 不变；后院不再有
	var anchors: Array = router.get_region_data(REGION)["facility_anchors"]
	var ap: Array = (anchors[0] as Dictionary)["pos"]
	var at := Vector3(ap[0], ap[1], ap[2])
	check.call(anchors.size() == 1 and absf(RegionWudangAlchemy.sample_walkable_height(Vector2(at.x, at.z)) - at.y) < 0.05, "anchor_on_dais", str(at))
	check.call(str(router.get_nearby_region_point(at).get("id", "")) == "alchemy_room", "anchor_prompts", str(router.get_nearby_region_point(at)))
	var outside := (router.get_region_data(BACK)["facility_anchors"] as Array).filter(func(f: Dictionary) -> bool: return f["facility_id"] == "alchemy_room")
	check.call(outside.is_empty(), "only_one_alchemy_anchor")
	var dq: Variant = main_node.dialogue_quest_manager
	var np: Array = (dq.npcs_by_id["npc_wudang_songhe"] as Dictionary)["pos"]
	check.call(dq.get_npc_ids_in_region(REGION).has("npc_wudang_songhe") and absf(RegionWudangAlchemy.sample_walkable_height(Vector2(np[0], np[2])) - float(np[1])) < 0.05, "songhe_by_the_furnace", str(np))
	var clip := WudangSectVerify._npcs_clipping_colliders(main_node, dq, ["npc_wudang_songhe"], String(region.collision_root.name))
	check.call(clip.is_empty(), "songhe_clear_of_colliders", str(clip))

	# 碰撞
	for c: Array in [
		["furnace", Vector3(0.0, 0.0, 2.0), Vector2(0.0, -1.0), "z", -0.4],
		["cabinet", Vector3(4.7, 0.0, -3.0), Vector2(0.0, -1.0), "z", -4.6],
		["shelf", Vector3(5.0, 0.0, -1.4), Vector2(1.0, 0.0), "-x", 6.5],
		["bellows", Vector3(-3.6, 0.0, 0.6), Vector2(0.0, -1.0), "z", -1.6],
		["desk", Vector3(4.5, 0.0, 0.3), Vector2(0.0, 1.0), "-z", 1.6],
		["wall_w", Vector3(-4.5, 0.0, 1.0), Vector2(-1.0, 0.0), "x", -6.75],
		["sill", Vector3(3.0, 0.0, 3.4), Vector2(0.0, 1.0), "-z", 4.48],
	]:
		var e: Vector3 = await main_node._push_direction(c[1], c[2], 60)
		var ok := false
		match String(c[3]):
			"z": ok = e.z >= float(c[4])
			"-z": ok = e.z <= float(c[4])
			"x": ok = e.x >= float(c[4])
			"-x": ok = e.x <= float(c[4])
		check.call(ok and e.y > -0.2, "blocked_" + String(c[0]), str(e))
	var up: Vector3 = await main_node._push_direction(Vector3(0.0, 0.0, 2.4), Vector2(0.0, -1.0), 60)
	check.call(absf(up.y - RegionWudangAlchemy.DAIS_Y) < 0.05, "step_onto_dais", str(up))

	# 跟随镜头下，家具不把侠客整个挡住
	var solid: Array[Dictionary] = []
	for mi in region.find_children("*", "MeshInstance3D", true, false):
		var owner_name := String(mi.name) + String(mi.get_parent().name)
		if owner_name.contains("Shell") or owner_name.contains("Kit") or owner_name.contains("Dais") or owner_name.contains("Stoker"):
			continue
		var se := OccluderFader.build_entry(mi.name, mi as Node3D)
		if not se.is_empty():
			solid.append(se)
	var spots := 0
	var hidden: Array[String] = []
	for gx in range(-6, 7):
		for gz in range(-4, 5):
			var gy := RegionWudangAlchemy.sample_walkable_height(Vector2(gx, gz))
			if gy < -900.0 or not main_node.save_manager.can_stand_at(Vector3(gx, gy, gz)):
				continue
			spots += 1
			var cam: Vector3 = main_node.follow_pose_at(0, Vector3(gx, gy, gz))["pos"]
			var d := Vector3(gx, gy + 1.0, gz) - cam
			for se: Dictionary in solid:
				if OccluderFader.ray_hits_entry(cam, d.normalized(), d.length(), se):
					hidden.append("%d,%d:%s" % [gx, gz, se["id"]])
					break
	check.call(spots > 30 and hidden.size() <= 4, "hero_visible", "spots=%d hidden=%s" % [spots, hidden])

	# 出门回到廊下，不会马上又被吸进去；门洞两边也走得出去
	for x: float in [-1.2, 0.0, 1.2]:
		if router.current_region_id != REGION:
			router.travel_to(REGION, "from_yard", true)
			for _i in range(5):
				await tree.physics_frame
		await main_node._push_direction(Vector3(x, 0.0, 3.4), Vector2(0.0, 1.0), 60)
		await _settle(tree, router)
		for _i in range(20):
			await tree.physics_frame
		check.call(router.current_region_id == BACK and player.position.distance_to(RegionWudangBack.AT + Vector3(8.0, 2.6, -13.1)) < 0.9, "exit_returns_to_porch_%.1f" % x, "%s %s" % [router.current_region_id, player.position])
	router.travel_to("T01_watertown_proto", "from_wudang", true)
	await tree.physics_frame
	await tree.process_frame
	check.call(main_node.get_child_count() == children and atmo.region_world_materials == main_node.village_mats["world_materials"] and atmo.region_env_override.is_empty(), "no_leak_after_round_trip", "%d -> %d" % [children, main_node.get_child_count()])

	if fails.is_empty():
		print("[WUDANG_ALCHEMY_VERIFY_PASS] All %d wudang alchemy room checks passed!" % passed[0])
	else:
		print("[WUDANG_ALCHEMY_VERIFY_FAIL] %d failed: %s" % [fails.size(), fails])
	tree.quit(0 if fails.is_empty() else 1)


static func _settle(tree: SceneTree, router: WorldRouter) -> void:
	for _i in range(240):
		await tree.process_frame
		if not router.is_transition_busy():
			return


static func _height(n: Node3D) -> float:
	var top := 0.0
	var parts := n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		parts.append(n)
	for mi in parts:
		top = maxf(top, (mi as MeshInstance3D).get_aabb().end.y)
	return top
