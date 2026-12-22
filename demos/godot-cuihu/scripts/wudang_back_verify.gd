class_name WudangBackVerify
extends RefCounted

## 看板 #54 无头门禁：--verify-wudang-back
## 后院：交互点和松鹤站位、脚下高度、碰撞（崖边掉不下去）、走路到得了丹房和静室、跟随镜头、换季积雪、月洞门切图、不漏节点。

const REGION := "S05_wudang_back"


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[WUDANG_BACK_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[WUDANG_BACK_FAIL] %s %s" % [label, detail])
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	check.call(router.validate_data().is_empty(), "regions_json_valid", str(router.validate_data()))
	var children := main_node.get_child_count()

	router.travel_to(REGION, "from_moon_gate", true)
	for _i in range(10):
		await tree.physics_frame
	check.call(router.current_region_id == REGION and not router.is_transition_busy(), "arrival_does_not_bounce_back", router.current_region_id)
	var region := router.active_region_node as RegionWudangBack
	var missing: Array[String] = []
	for ln in ["WB_Alchemy", "WB_Wing", "WB_Pavilion", "WB_Well", "WB_Furnace", "WB_Cushion", "WB_MoonGate", "WB_HerbFrame_5", "WB_Waterfall"]:
		if region == null or region.find_child(ln, true, false) == null:
			missing.append(ln)
	check.call(missing.is_empty(), "landmarks_built", str(missing))
	check.call(not (main_node.get_node("Environment/CuihuWater") as Node3D).visible, "no_shared_water")

	# 像素密度和点采样
	var density := PixelDensityAudit.collect(region)
	var coarse: Array[String] = []
	for k: Variant in density.keys():
		var ratio := float((density[k] as Dictionary)["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			coarse.append("%s %.2fx" % [k, ratio])
	var linear: int = main_node._count_linear_filtered_world_mats(region)
	check.call(density.size() >= 10 and coarse.is_empty() and linear == 0, "pixel_density_and_nearest", "mats=%d off=%s linear=%d" % [density.size(), coarse, linear])

	# 换季：首次进图就登记齐
	atmo.set_atmosphere_from_names("WINTER", "PRECIP", false, true)
	await tree.process_frame
	await tree.process_frame
	var au := WudangGateVerify.season_audit(region, atmo, ["WB_Alchemy", "WB_Wing", "WB_Pavilion", "WB_Well", "WB_Jar", "WB_Firewood", "WB_HerbFrame", "WB_DryRack", "WB_Furnace", "WB_Cushion", "WB_MoonGate", "WB_Wall", "WB_Lamp", "WB_Rock", "Kit_"], RegionWudangBack.SHELTER_MIN.x)
	check.call(int(au["checked"]) > 60 and (au["stale"] as Array).is_empty(), "all_stone_follows_season_on_first_visit", "%d surfaces, stale=%s" % [au["checked"], (au["stale"] as Array).slice(0, 8)])
	check.call(atmo.region_veg_materials.has(CragFlora.material()), "grass_gets_wind")
	atmo.set_atmosphere_from_names("SPRING", "MISTY", false, true)

	# 交互点、松鹤都站在地上；走近有提示
	var data := router.get_region_data(REGION)
	for fa: Dictionary in data["facility_anchors"]:
		var ap: Array = fa["pos"]
		var ah := RegionWudangBack.sample_walkable_height(Vector2(ap[0], ap[2]))
		check.call(absf(ah - float(ap[1])) < 0.1, "anchor_on_ground_" + str(fa["facility_id"]), "%.2f / %.2f" % [ah, float(ap[1])])
		var near := router.get_nearby_region_point(Vector3(ap[0], ap[1], ap[2]))
		check.call(str(near.get("id", "")) == str(fa["facility_id"]), "anchor_prompts_" + str(fa["facility_id"]), str(near.get("prompt", "")))
	var np: Array = (main_node.dialogue_quest_manager.npcs_by_id["npc_wudang_songhe"] as Dictionary)["pos"]
	var nh := RegionWudangBack.sample_walkable_height(Vector2(np[0], np[2]))
	check.call(absf(nh - float(np[1])) < 0.08 and main_node.dialogue_quest_manager.get_npc_ids_in_region(REGION).has("npc_wudang_songhe"), "songhe_by_the_furnace", "%.2f / %.2f" % [nh, float(np[1])])
	var clip := WudangSectVerify._npcs_clipping_colliders(main_node, main_node.dialogue_quest_manager, ["npc_wudang_songhe"], String(region.collision_root.name))
	check.call(clip.is_empty(), "songhe_clear_of_colliders", str(clip))

	# 脚下高度：院子 → 石阶 → 丹房廊下；院子 → 崖路 → 静室
	for route: Array in [["alchemy", [Vector2(1.0, 0.0), Vector2(1.0, -9.6), Vector2(8.0, -9.4), Vector2(9.2, -9.4), Vector2(9.2, -13.0)], RegionWudangBack.FLOOR_Y], ["pavilion", [Vector2(1.0, 0.7), Vector2(22.4, 0.7)], RegionWudangBack.PAVILION_Y]]:
		var worst := 0.0
		var pts: Array = route[1]
		var prev := RegionWudangBack.sample_walkable_height(pts[0])
		for i in range(pts.size() - 1):
			var n := int((pts[i + 1] as Vector2).distance_to(pts[i]) / 0.1)
			for k in range(1, n + 1):
				var y := RegionWudangBack.sample_walkable_height((pts[i] as Vector2).lerp(pts[i + 1], float(k) / float(n)))
				worst = maxf(worst, absf(y - prev))
				prev = y
		check.call(worst < 0.2 and absf(prev - float(route[2])) < 0.03, "walk_height_" + String(route[0]), "max step %.3f, end %.2f" % [worst, prev])

	# 碰撞：崖边、院墙、建筑都挡得住；阈值贴着碰撞体，少了哪个都会被查出来
	for c: Array in [
		["crag_south", Vector3(20.0, 0.2, 3.0), Vector2(0.0, 1.0), "-z", 3.95],
		["crag_east", Vector3(25.2, 0.2, 2.8), Vector2(1.0, 0.0), "-x", 25.6],
		["crag_north", Vector3(19.0, 0.2, -3.0), Vector2(0.0, -1.0), "z", -3.95],
		["path_south", Vector3(16.0, 0.04, 1.4), Vector2(0.0, 1.0), "-z", 2.0],
		["path_north", Vector3(16.0, 0.04, 0.0), Vector2(0.0, -1.0), "z", -0.6],
		["yard_east", Vector3(12.8, 0.04, -4.0), Vector2(1.0, 0.0), "-x", 13.18],
		["yard_south", Vector3(1.0, 0.04, 7.4), Vector2(0.0, 1.0), "-z", 8.7],
		["terrace_rail", Vector3(6.0, 2.2, -9.4), Vector2(0.0, 1.0), "-z", -9.05],
		["terrace_east", Vector3(13.0, 2.2, -10.4), Vector2(1.0, 0.0), "-x", 13.7],
		["wing", Vector3(-9.0, 0.04, -1.6), Vector2(0.0, -1.0), "z", -2.8],
		["alchemy_wall", Vector3(8.0, 2.6, -13.2), Vector2(0.0, -1.0), "z", -14.86],
		["furnace", Vector3(8.0, 2.2, -9.4), Vector2(0.0, -1.0), "z", -9.85],
		["boulder_west", Vector3(-14.4, 0.04, 6.2), Vector2(0.0, 1.0), "-z", 7.1],
		["boulder_south", Vector3(3.6, 0.04, 6.8), Vector2(0.0, 1.0), "-z", 7.75],
		["sapling_south", Vector3(1.2, 0.04, 6.4), Vector2(0.0, 1.0), "-z", 7.65],
		["sapling_north", Vector3(4.6, 0.04, -4.0), Vector2(0.0, -1.0), "z", -5.25],
		["pavilion_bench", Vector3(22.4, 0.34, -1.9), Vector2(0.0, -1.0), "z", -2.6],
	]:
		var e: Vector3 = await main_node._push_direction(c[1], c[2], 60)
		var ok := false
		match String(c[3]):
			"z": ok = e.z >= float(c[4])
			"-z": ok = e.z <= float(c[4])
			"-x": ok = e.x <= float(c[4])
		check.call(ok and e.y > -0.5, "blocked_" + String(c[0]), str(e))
	check.call(router.current_region_id == REGION, "still_in_back_after_pushes")
	var up: Vector3 = await main_node._push_direction(Vector3(1.0, 0.04, -1.8), Vector2(0.0, -1.0), 200)
	check.call(up.z < -8.8 and up.y > 2.1, "climb_to_alchemy", str(up))
	var porch: Vector3 = await main_node._push_direction(Vector3(9.2, 2.2, -11.4), Vector2(0.0, -1.0), 60)
	check.call(porch.z < -12.7 and absf(porch.y - 2.6) < 0.05, "climb_porch_steps", str(porch))
	var crag: Vector3 = await main_node._push_direction(Vector3(12.0, 0.04, 0.8), Vector2(1.0, 0.0), 260)
	check.call(crag.x > 21.0 and absf(crag.y - RegionWudangBack.PAVILION_Y) < 0.05, "walk_to_pavilion", str(crag))

	# 默认跟随镜头：能走的地方都看得见侠客
	region.set_process(false)
	var solid: Array[Dictionary] = []
	for mi in region.find_children("*", "MeshInstance3D", true, false):
		var mn := String(mi.name)
		if mn.begins_with("Ground") or mn.begins_with("KitWedge") or mn.begins_with("Mist") or mn.begins_with("WB_Disciple") or mn.begins_with("@MeshInstance3D"):
			continue
		var se := OccluderFader.build_entry(mi.name, mi as Node3D)
		if not se.is_empty():
			solid.append(se)
	var spots := 0
	var hidden: Array[String] = []
	for gx in range(-15, 26):
		for gz in range(-13, 9):
			var gy := RegionWudangBack.sample_walkable_height(Vector2(gx, gz))
			if gy < -900.0 or absi(gx + 9) <= 5 and gz <= -3 or gz <= -13: # 厢房里面、廊柱后面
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
	check.call(spots > 300 and hidden.size() <= 3, "hero_visible_everywhere", "spots=%d hidden=%s" % [spots, hidden])
	region.get_occluder_fader().restore_all()
	region.set_process(true)

	# 植被
	var plants := 0
	var off: Array[String] = []
	for n in region.find_children("Bed_*", "MultiMeshInstance3D", true, false):
		var roots: PackedVector3Array = n.get_meta(PlantBeds.ROOTS_META)
		plants += roots.size()
		for q in roots:
			var gap := q.y - RegionWudangBack.ground_mesh_height(Vector2(q.x, q.z))
			if gap > 0.06 or gap < -0.6:
				off.append(str(q))
	check.call(plants > 500 and off.is_empty(), "plant_beds_dense_and_grounded", "%d plants, off=%s" % [plants, off.slice(0, 5)])

	# 走出月洞门回到玉虚宫；切图不漏节点
	await main_node._push_direction(Vector3(-15.6, 0.04, 3.4), Vector2(-1.0, 0.0), 24)
	for _i in range(240):
		await tree.process_frame
		if not router.is_transition_busy():
			break
	check.call(router.current_region_id == "S05_wudang_mountain" and player.position.distance_to(Vector3(13.0, 1.8, -12.6)) < 0.3, "moon_gate_returns_to_plaza", "%s %s" % [router.current_region_id, player.position])
	router.travel_to("T01_watertown_proto", "from_wudang", true)
	await tree.physics_frame
	await tree.process_frame
	check.call(main_node.get_child_count() == children and atmo.region_world_materials.is_empty(), "no_leak_after_round_trip", "%d -> %d" % [children, main_node.get_child_count()])

	if fails.is_empty():
		print("[WUDANG_BACK_VERIFY_PASS] All %d wudang back courtyard checks passed!" % passed[0])
	else:
		print("[WUDANG_BACK_VERIFY_FAIL] %d failed: %s" % [fails.size(), fails])
	tree.quit(0 if fails.is_empty() else 1)
