class_name WudangBackVerify
extends RefCounted

## 看板 #54 无头门禁：--verify-wudang-back
## 后院：交互点、脚下高度、碰撞（崖边掉不下去）、走路到得了丹房和静室、跟随镜头、换季积雪、走月洞门和林间小路回广场、不漏节点。坐标都是本块坐标，加 AT 才是整张图。

const REGION := "S05_wudang_mountain"
const AT := RegionWudangBack.AT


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
	var whole := router.active_region_node as RegionWudangMountain
	var region := whole.parts[2] as RegionWudangBack
	var missing: Array[String] = []
	for ln in ["WB_Alchemy", "WB_Wing", "WB_Pavilion", "WB_Well", "WB_Ding_1", "WB_Cushion", "WB_MoonGate", "WB_HerbFrame_5", "WB_Waterfall"]:
		if region == null or region.find_child(ln, true, false) == null:
			missing.append(ln)
	check.call(missing.is_empty(), "landmarks_built", str(missing))
	check.call(not (main_node.get_node("Environment/CuihuWater") as Node3D).visible, "no_shared_water")

	# 挡土墙的墙面不能和土坡的立面叠在一处，叠了镜头一动就闪（看板 #117）
	var flicker: Array[String] = []
	var walls := 0
	for seam: MeshInstance3D in whole.find_children("GroundSeam*", "MeshInstance3D", true, false):
		var sb := seam.global_transform * seam.get_aabb()
		if sb.size.z > 0.01:
			continue
		for w: MeshInstance3D in whole.find_children("*", "MeshInstance3D", true, false):
			if not w.mesh is BoxMesh:
				continue
			var wb := w.global_transform * w.get_aabb()
			walls += 1
			if absf(wb.end.z - sb.end.z) < 0.01 and minf(wb.end.x, sb.end.x) - maxf(wb.position.x, sb.position.x) > 0.05 and minf(wb.end.y, sb.end.y) - maxf(wb.position.y, sb.position.y) > 0.05:
				flicker.append("%s %s" % [seam.name, wb])
	check.call(walls > 20 and flicker.is_empty(), "walls_do_not_flicker", "%d pairs %s" % [walls, flicker])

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
	check.call(atmo.get_season_name() == "SPRING" and atmo.get_weather_name() == "CLEAR", "default_spring_clear")
	atmo.set_atmosphere_from_names("WINTER", "PRECIP", false, true)
	await tree.process_frame
	await tree.process_frame
	var au := WudangGateVerify.season_audit(region, atmo, ["WB_Alchemy", "WB_Wing", "WB_Pavilion", "WB_Well", "WB_Jar", "WB_Firewood", "WB_HerbFrame", "WB_DryRack", "WB_Ding", "WB_Cushion", "WB_MoonGate", "WB_Wall", "WB_Lamp", "WB_Rock", "WB_WildGate", "WB_WildFence", "Kit_"], RegionWudangBack.SHELTER_MIN.x + AT.x)
	var paving := MountainKit.paving_audit(region)
	check.call(int(paving["cells"]) > 60 and (paving["weeds"] as Array).is_empty() and (paving["holes"] as Array).is_empty(), "paving_clean_and_whole", "%d cells, weeds=%s holes=%s" % [paving["cells"], (paving["weeds"] as Array).slice(0, 6), (paving["holes"] as Array).slice(0, 6)])
	check.call(int(au["checked"]) > 60 and (au["stale"] as Array).is_empty(), "all_stone_follows_season_on_first_visit", "%d surfaces, stale=%s" % [au["checked"], (au["stale"] as Array).slice(0, 8)])
	check.call(atmo.region_veg_materials.has(CragFlora.material()), "grass_gets_wind")
	atmo.set_atmosphere_from_names("SUMMER", "CLEAR", false, true)

	# 交互点落在地上；走近有提示
	var data := router.get_region_data(REGION)
	for fa: Dictionary in data["facility_anchors"]:
		var ap: Array = fa["pos"]
		var ah := RegionWudangMountain.sample_walkable_height(Vector2(ap[0], ap[2]))
		check.call(absf(ah - float(ap[1])) < 0.1, "anchor_on_ground_" + str(fa["facility_id"]), "%.2f / %.2f" % [ah, float(ap[1])])
		var near := router.get_nearby_region_point(Vector3(ap[0], ap[1], ap[2]))
		check.call(str(near.get("id", "")) == str(fa["facility_id"]), "anchor_prompts_" + str(fa["facility_id"]), str(near.get("prompt", "")))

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
		["alchemy_wall", Vector3(5.5, 2.6, -13.2), Vector2(0.0, -1.0), "z", -14.86],
		["ding", Vector3(5.6, 2.2, -9.6), Vector2(0.0, -1.0), "z", -10.6],
		["boulder_west", Vector3(-14.4, 0.04, 6.2), Vector2(0.0, 1.0), "-z", 7.1],
		["boulder_south", Vector3(3.6, 0.04, 6.8), Vector2(0.0, 1.0), "-z", 7.75],
		["sapling_south", Vector3(1.2, 0.04, 6.4), Vector2(0.0, 1.0), "-z", 7.65],
		["sapling_north", Vector3(4.6, 0.04, -4.0), Vector2(0.0, -1.0), "z", -5.25],
		["pavilion_bench", Vector3(22.4, 0.34, -1.9), Vector2(0.0, -1.0), "z", -2.6],
	]:
		var e: Vector3 = await main_node._push_direction(c[1] + AT, c[2], 60) - AT
		var ok := false
		match String(c[3]):
			"z": ok = e.z >= float(c[4])
			"-z": ok = e.z <= float(c[4])
			"-x": ok = e.x <= float(c[4])
		check.call(ok and e.y > -0.5, "blocked_" + String(c[0]), str(e))
	check.call(router.current_region_id == REGION, "still_in_back_after_pushes")
	var up: Vector3 = await main_node._push_direction(AT + Vector3(1.0, 0.04, -1.8), Vector2(0.0, -1.0), 200) - AT
	check.call(up.z < -8.8 and up.y > 2.1, "climb_to_alchemy", str(up))
	var porch: Vector3 = await main_node._push_direction(AT + Vector3(9.2, 2.2, -11.4), Vector2(0.0, -1.0), 40) - AT
	check.call(porch.z < -12.7 and absf(porch.y - 2.6) < 0.05, "climb_porch_steps", str(porch))
	var crag: Vector3 = await main_node._push_direction(AT + Vector3(12.0, 0.04, 0.8), Vector2(1.0, 0.0), 260) - AT
	check.call(crag.x > 21.0 and absf(crag.y - RegionWudangBack.PAVILION_Y) < 0.05, "walk_to_pavilion", str(crag))

	# 默认跟随镜头：能走的地方都看得见侠客
	WudangGateVerify.freeze(whole, true)
	var solid := WudangGateVerify.solids(whole)
	var spots := 0
	var hidden: Array[String] = []
	for gx in range(-15, 26):
		for gz in range(-13, 9):
			var gy := RegionWudangBack.sample_walkable_height(Vector2(gx, gz))
			if gy < -900.0 or absi(gx + 9) <= 5 and gz <= -3 or gz <= -13: # 厢房里面、廊柱后面
				continue
			spots += 1
			var hero := AT + Vector3(gx, gy, gz)
			var cam: Vector3 = main_node.follow_pose_at(0, hero)["pos"]
			whole.sync_camera_occlusion(cam, hero)
			var by := WudangGateVerify.hidden_by(cam, hero, solid)
			if by != "":
				hidden.append("%d,%d:%s" % [gx, gz, by])
	check.call(spots > 300 and hidden.size() <= 3, "hero_visible_everywhere", "spots=%d hidden=%s" % [spots, hidden])
	WudangGateVerify.freeze(whole, false)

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
	check.call(plants > 300 and off.is_empty(), "plant_beds_dense_and_grounded", "%d plants, off=%s" % [plants, off.slice(0, 5)])

	# 走出月洞门就是玉虚宫前的高台，不切图
	var out: Vector3 = await main_node._push_direction(AT + Vector3(-14.6, 0.04, 3.4), Vector2(-1.0, 0.0), 60)
	check.call(router.current_region_id == REGION and out.x < 14.0 and absf(out.y - 1.8) < 0.05, "moon_gate_walks_through", str(out))
	# 院子南边的石阶 → 林间小路 → 广场，一路走得通
	player.set_pose(Vector3(24.6, 1.8, -9.0), 0, 0)
	var worst2 := 0.0
	for goal: Vector2 in [Vector2(24.6, -1.6), Vector2(24.0, 0.8), Vector2(20.6, 3.7), Vector2(16.0, 4.8), Vector2(11.0, 4.6)]:
		player.use_forced_input = true
		for _i in range(400):
			var to := goal - Vector2(player.position.x, player.position.z)
			if to.length() < 0.25:
				break
			player.forced_input = to.normalized()
			var y0 := player.position.y
			await tree.physics_frame
			worst2 = maxf(worst2, absf(player.position.y - y0))
	player.forced_input = Vector2.ZERO
	player.use_forced_input = false
	check.call(router.current_region_id == REGION and Vector2(player.position.x, player.position.z).distance_to(Vector2(11.0, 4.6)) < 0.4 and worst2 < 0.2, "lane_leads_to_plaza", "%s step %.2f" % [player.position, worst2])
	router.travel_to("T01_watertown_proto", "from_wudang", true)
	await tree.physics_frame
	await tree.process_frame
	check.call(main_node.get_child_count() == children and atmo.region_world_materials == main_node.village_mats["world_materials"], "no_leak_after_round_trip", "%d -> %d" % [children, main_node.get_child_count()])

	if fails.is_empty():
		print("[WUDANG_BACK_VERIFY_PASS] All %d wudang back courtyard checks passed!" % passed[0])
	else:
		print("[WUDANG_BACK_VERIFY_FAIL] %d failed: %s" % [fails.size(), fails])
	tree.quit(0 if fails.is_empty() else 1)
