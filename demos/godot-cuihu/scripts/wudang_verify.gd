class_name WudangVerify
extends RefCounted

## 看板 #13 自动化无头门禁：--verify-wudang
## 校验 S05_wudang_mountain 双向切图（T01↔S05）、太极广场和玉虚宫（看板 #53 重做）
## 地面高度与关键碰撞围栏、设施交互锚点、AtmosphereSystem 四季天气与防雪排斥盒、像素密度与零泄漏。

static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[WD_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[WD_FAIL] " + msg)
			failures.append(msg)

	var player: PlayerController = main_node.player
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	var router: WorldRouter = main_node.world_router
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager

	check.call(router != null and dq != null and atmo != null, "subsystems_ready")
	var reg_errs := router.validate_data()
	check.call(reg_errs.is_empty(), "world_regions_json_valid", str(reg_errs))

	# 1. 这张图用到的 GLB 都在
	var glbs_ok := true
	for gn in ["wd_taiji.glb", "wd_gate.glb", "wd_kit.glb", "wd_pine_steps.glb"]:
		if GlbLoader.load_scene(gn) == null:
			glbs_ok = false
			print("[WD_FAIL] missing GLB: " + gn)
	check.call(glbs_ok, "wudang_glbs_loadable")

	# 2. T01 Wudang portal exists clear of the west road portal, and carries debug metadata
	var wd_area := main_node.get_node_or_null("T01WudangPortalRoot/PortalArea3D_ToWudang") as Area3D
	var hf_area := main_node.get_node_or_null("T01WestPortalRoot/PortalArea3D_ToHeifeng") as Area3D
	var sep_ok := wd_area != null and hf_area != null and wd_area.position.distance_to(hf_area.position) > 2.8
	check.call(sep_ok and wd_area.collision_layer == 0, "t01_wudang_portal_safe_and_separated", str(wd_area.position if wd_area else Vector3.ZERO))
	var t01_data := router.get_region_data("T01_watertown_proto")
	var wd_portal_debug := false
	for pd: Dictionary in t01_data.get("portals", []):
		if str(pd.get("portal_id", "")) == "portal_to_wudang":
			wd_portal_debug = bool(pd.get("debug", false)) and str(pd.get("debug_note", "")) != ""
	check.call(wd_portal_debug, "t01_wudang_portal_marked_debug")

	var baseline_children := main_node.get_child_count()

	# 3. Enter S05_wudang_mountain via T01 portal proximity
	player.set_pose(Vector3(-7.80, 0.67, 2.38), 1, 0)
	await tree.physics_frame
	await tree.process_frame
	# 没问过清风使，路口没有武当的碑也走不进去；旧存档已经上过武当的照常能走
	var stele := router.t01_wudang_portal_root
	var marked := dq.world_sects_marked
	dq.world_sects_marked = false
	var been := router.visited_regions.duplicate()
	router.visited_regions.erase("S05_wudang_mountain")
	router.refresh_wudang_road()
	check.call(str(dq.get_nearest_interactable().get("id", "")) != "portal_to_wudang" and not stele.visible, "wudang_road_hidden_before_asking")
	router.visited_regions["S05_wudang_mountain"] = true
	router.refresh_wudang_road()
	check.call(str(dq.get_nearest_interactable().get("id", "")) == "portal_to_wudang" and stele.visible, "old_save_keeps_wudang_road")
	router.visited_regions.erase("S05_wudang_mountain")
	dq.run_action("mark_world_sects")
	check.call(stele.visible, "wudang_road_opens_after_asking", str(marked))
	router.visited_regions = been
	var near_p := dq.get_nearest_interactable()
	check.call(str(near_p.get("type", "")) == "portal" and str(near_p.get("id", "")) == "portal_to_wudang", "t01_wudang_portal_detected", str(near_p.get("prompt", "")))

	check.call(dq.try_interact_nearby(true), "travel_to_wudang_triggered")
	await tree.physics_frame
	await tree.process_frame

	# 石碑落在山门前的山路上；再到广场
	check.call(router.current_region_id == "S05_wudang_mountain" and player.position.z > 50.0, "cuihu_leads_to_gate", "%s %s" % [router.current_region_id, player.position])
	router.travel_to("S05_wudang_mountain", "from_mountain_gate", true)
	await tree.physics_frame
	await tree.process_frame
	check.call(router.current_region_id == "S05_wudang_mountain" and router.active_region_node != null, "arrived_in_s05_wudang_mountain")
	check.call(player.position.distance_to(Vector3(0.0, RegionWudangMountain.sample_walkable_height(Vector2(0.0, 13.4)), 13.4)) < 0.08, "wudang_gate_spawn_pos", str(player.position))
	check.call(atmo.get_season_name() == "SUMMER" and atmo.get_weather_name() == "CLEAR", "wudang_default_summer_clear", "%s/%s" % [atmo.get_season_name(), atmo.get_weather_name()])
	if main_node.audio_manager != null:
		check.call(main_node.audio_manager.resolved_region_id != "", "wudang_audio_fallback_no_error", main_node.audio_manager.resolved_region_id)

	# 4. Dry shelter exclusion box registered on AtmosphereSystem for Yuxu Hall
	check.call(atmo.region_shelter_min.distance_to(RegionWudangMountain.SHELTER_MIN) < 0.05 and atmo.region_shelter_max.distance_to(RegionWudangMountain.SHELTER_MAX) < 0.05, "wudang_yuxu_shelter_box_active")
	# Cycle to WINTER SNOW and confirm shelter box uniform persists on region world materials
	atmo.set_atmosphere_from_names("WINTER", "PRECIP", false, true)
	var shelter_persists := not atmo.region_world_materials.is_empty()
	for wm in atmo.region_world_materials:
		var smin: Variant = wm.get_shader_parameter("shelter_min")
		if not (smin is Vector3) or (smin as Vector3).distance_to(RegionWudangMountain.SHELTER_MIN) > 0.05:
			shelter_persists = false
	check.call(shelter_persists, "winter_snow_preserves_yuxu_shelter_box")
	var au := WudangGateVerify.season_audit(router.active_region_node, atmo, ["WT_Hall", "WT_Base", "WT_Dorm", "WT_Moon", "WT_Wall", "WT_Censer", "WT_WeaponRack", "WT_Stakes", "WT_TaijiDisc", "Kit_", "WT_Rock", "WT_Lamp"], RegionWudangMountain.SHELTER_MIN.x)
	# 舞剑弟子：十二人都用新剑式，时间走了格子就换
	var swords := router.active_region_node.find_children("WT_Drill_*", "MeshInstance3D", true, false)
	var sword_ok := swords.size() == 12
	var seen_cols := {}
	for step in range(8):
		(router.active_region_node as MountainRegion)._process(0.5)
		var col := -1.0
		for sw in swords:
			var sm := (sw as MeshInstance3D).material_override as ShaderMaterial
			var fc: Vector2 = sm.get_shader_parameter("frame_coords")
			sword_ok = sword_ok and sm.get_shader_parameter("grid_size") == MountainRegion.SWORD_GRID and fc.y == (0.0 if (sw as Node3D).position.x < 0.0 else 1.0)
			sword_ok = sword_ok and (col < 0.0 or fc.x == col) and is_equal_approx(((sw as MeshInstance3D).mesh as QuadMesh).size.x, 160.0 * PlayerController.PIXEL_SIZE) and sm.get_shader_parameter("albedo_tex") == TextureLoader.load_tex("npc_wudang_sword_sheet.png")
			col = fc.x
			seen_cols[fc.x] = true
	check.call(sword_ok and seen_cols.size() >= 5, "drill_disciples_play_sword_form", "%d disciples, frames=%s" % [swords.size(), seen_cols.keys()])
	var paving := MountainKit.paving_audit(router.active_region_node)
	check.call(int(paving["cells"]) > 60 and (paving["weeds"] as Array).is_empty() and (paving["holes"] as Array).is_empty(), "paving_clean_and_whole", "%d cells, weeds=%s holes=%s" % [paving["cells"], (paving["weeds"] as Array).slice(0, 6), (paving["holes"] as Array).slice(0, 6)])
	check.call(int(au["checked"]) > 40 and (au["stale"] as Array).is_empty(), "all_stone_follows_season_on_first_visit", "%d surfaces, stale=%s" % [au["checked"], (au["stale"] as Array).slice(0, 8)])
	check.call(atmo.region_veg_materials.has(CragFlora.material()), "grass_gets_wind")
	atmo.set_atmosphere_from_names("SUMMER", "CLEAR", false, true)

	# 5. 这张图的交互点：演武场和静室（拜师在大殿里，炼丹在丹房里）
	var wd_data := router.get_region_data("S05_wudang_mountain")
	var fac_list: Array = wd_data.get("facilities", [])
	var fac_anchors: Array = wd_data.get("facility_anchors", [])
	check.call(fac_list.has("taiji_courtyard") and fac_list.has("meditation_room") and fac_anchors.size() == 2, "wudang_facility_anchors_present", "anchors=%d" % fac_anchors.size())

	# 6. 脚下高度：从山路口过牌坊、半山平台、广场，一路走到殿门口，每 0.1 米的高差不超过 0.2
	var worst := 0.0
	var wz := 60.0
	var prev := RegionWudangMountain.sample_walkable_height(Vector2(0.0, wz))
	while wz > RegionWudangMountain.PORCH_WALL_Z + 0.1:
		wz -= 0.1
		var wy := RegionWudangMountain.sample_walkable_height(Vector2(0.0, wz))
		worst = maxf(worst, absf(wy - prev))
		prev = wy
	check.call(worst < 0.2 and absf(prev - RegionWudangMountain.FLOOR_Y) < 0.02, "walk_height_continuous", "max step %.3f, porch %.2f" % [worst, prev])
	var h_void := RegionWudangMountain.sample_walkable_height(Vector2(-15.0, 12.0))
	check.call(absf(RegionWudangMountain.sample_walkable_height(Vector2(9.9, -7.5)) - 1.8) < 0.02 and absf(RegionWudangMountain.sample_walkable_height(Vector2(-16.0, 3.0))) < 0.02 and h_void < -900.0, "terrace_yard_void_heights")
	for fa: Dictionary in fac_anchors:
		var ap: Array = fa["pos"]
		var ah := RegionWudangMountain.sample_walkable_height(Vector2(float(ap[0]), float(ap[2])))
		check.call(absf(ah - float(ap[1])) < 0.1, "anchor_on_ground_" + str(fa["facility_id"]), "%.2f / %.2f" % [ah, float(ap[1])])

	# 7. 主要建筑都在
	var lm := router.active_region_node.get_node_or_null("WudangLandmarks")
	var missing: Array[String] = []
	for ln in ["WT_Hall", "WT_Base", "WT_Dorm", "WT_Censer_0", "WT_WeaponRack", "WT_Stakes"]:
		if lm == null or lm.get_node_or_null(ln) == null:
			missing.append(ln)
	check.call(missing.is_empty(), "landmarks_instantiated", str(missing))
	check.call(not (main_node.get_node("Environment/CuihuWater") as Node3D).visible, "no_water_around_plaza")

	# 8. Pixel Density Audit & Nearest filtering check on Wudang region (0 violations!)
	var wd_report := PixelDensityAudit.collect(router.active_region_node)
	var wd_px_bad := 0
	for k in wd_report.keys():
		var ratio := float((wd_report[k] as Dictionary)["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			print("[WD_FAIL] Wudang pixel density violation: %s ratio=%.2fx (m_per_px=%.5f)" % [k, ratio, float((wd_report[k] as Dictionary)["m_per_px"])])
			wd_px_bad += 1
	var wd_lin_bad: int = main_node._count_linear_filtered_world_mats(router.active_region_node)
	check.call(wd_report.size() >= 10 and wd_px_bad == 0 and wd_lin_bad == 0, "wudang_pixel_density_and_nearest_zero_violations", "mats=%d px_bad=%d lin_bad=%d" % [wd_report.size(), wd_px_bad, wd_lin_bad])

	for rock: Array in [["terrace_rock", Vector3(-13.6, 1.8, -10.4), -11.3], ["banner_west", Vector3(-7.6, 1.8, -9.8), -10.5], ["banner_east", Vector3(7.6, 1.8, -9.8), -10.5]]:
		var re: Vector3 = await main_node._push_direction(rock[1], Vector2(0.0, -1.0), 24)
		check.call(re.z > float(rock[2]), "blocked_" + String(rock[0]), str(re))

	# 9. Physics collision checks (no falloff, no clipping into hall wall / cauldron / cliff edge)
	for c: Array in [
		["hall_wall", Vector3(3.2, 2.3, -13.2), Vector2(0.0, -1.0), "z", -14.45],
		["base_edge", Vector3(6.0, 1.8, -10.4), Vector2(0.0, -1.0), "z", -11.7],
		["base_edge_from_porch", Vector3(5.6, 2.3, -12.4), Vector2(0.0, 1.0), "-z", -11.8],
		["moon_wall", Vector3(13.4, 1.8, -10.6), Vector2(1.0, 0.0), "-x", 14.6],
		["terrace_rail", Vector3(5.5, 1.8, -7.6), Vector2(0.0, 1.0), "-z", -6.7],
		["terrace_west", Vector3(-13.6, 1.8, -8.4), Vector2(-1.0, 0.0), "x", -15.3],
		["plaza_south_rail", Vector3(8.0, 0.04, 9.4), Vector2(0.0, 1.0), "-z", 10.3],
		["plaza_east_rail", Vector3(12.0, 0.04, 1.0), Vector2(1.0, 0.0), "-x", 13.0],
		["terrace_wall", Vector3(-6.0, 0.04, -3.4), Vector2(0.0, -1.0), "z", -6.5],
		["landing_east", Vector3(6.0, -2.0, 21.0), Vector2(1.0, 0.0), "-x", 6.85],
		["pool", Vector3(-6.0, -2.0, 21.0), Vector2(-1.0, 0.0), "x", -7.1],
		["lane_side", Vector3(20.6, 0.0, 3.6), Vector2(0.6, 0.8), "-z", 5.2],
		["yard_west", Vector3(-19.0, 0.0, 3.6), Vector2(-1.0, 0.0), "x", -20.2],
	]:
		var e: Vector3 = await main_node._push_direction(c[1], c[2], 60)
		var ok := false
		match String(c[3]):
			"z": ok = e.z >= float(c[4])
			"-z": ok = e.z <= float(c[4])
			"x": ok = e.x >= float(c[4])
			"-x": ok = e.x <= float(c[4])
		check.call(ok and e.y > (c[1] as Vector3).y - 0.8, "blocked_" + String(c[0]), str(e))
	check.call(router.current_region_id == "S05_wudang_mountain", "still_in_region_after_pushes")
	# 三道石阶都走得上去，殿前踏步也走得上去
	for c: Array in [["mid", 0.0], ["west", -9.9], ["east", 9.9]]:
		var e: Vector3 = await main_node._push_direction(Vector3(float(c[1]), 0.04, -0.4), Vector2(0.0, -1.0), 200)
		check.call(e.z < -6.9 and e.y > 1.75, "climb_%s_stairs" % c[0], str(e))
	var porch: Vector3 = await main_node._push_direction(Vector3(1.0, 1.8, -10.0), Vector2(0.0, -1.0), 74)
	check.call(porch.z < -12.0 and absf(porch.y - 2.3) < 0.05, "climb_porch_steps", str(porch))
	var yard: Vector3 = await main_node._push_direction(Vector3(-11.6, 0.04, 3.2), Vector2(-1.0, 0.0), 120)
	check.call(yard.x < -15.0, "walk_into_dorm_yard", str(yard))

	# 9b. 默认跟随镜头：能走的地方上半身都看得见
	var wd_region := router.active_region_node as RegionWudangMountain
	WudangGateVerify.freeze(wd_region, true)
	var solid := WudangGateVerify.solids(wd_region)
	var spots := 0
	var hidden_spots: Array[String] = []
	for gx in range(-19, 27):
		for gz in range(-14, 27):
			var gy := RegionWudangMountain.sample_walkable_height(Vector2(gx, gz))
			if gy < -900.0 or RegionWudangMountain.in_back(Vector3(gx, 0.0, gz)) or gz <= -13 and absi(gx) <= 9: # 廊柱后面被细柱子挡一下是正常的
				continue
			spots += 1
			var hero := Vector3(gx, gy, gz)
			var cam_p: Vector3 = main_node.follow_pose_at(0, hero)["pos"]
			wd_region.sync_camera_occlusion(cam_p, hero)
			var by := WudangGateVerify.hidden_by(cam_p, hero, solid)
			if by != "":
				hidden_spots.append("%d,%d:%s" % [gx, gz, by])
	check.call(spots > 100 and hidden_spots.size() <= 3, "follow_cam_hero_visible_everywhere", "spots=%d hidden=%s" % [spots, str(hidden_spots)])
	wd_region.restore_occluders()
	# 香炉挡住侠客时让开、影子留着，走到前面又回来
	var censer := wd_region.find_child("WT_Censer_0", true, false) as Node3D
	var behind := Vector3(censer.position.x, 1.8, censer.position.z - 1.3)
	wd_region.sync_camera_occlusion(main_node.follow_pose_at(0, behind)["pos"], behind)
	check.call(not censer.visible and wd_region.get_occluder_fader().has_shadow_stand_in("WT_Censer_0"), "censer_yields_and_keeps_shadow")
	var ahead := Vector3(censer.position.x, 1.8, censer.position.z + 1.3)
	wd_region.sync_camera_occlusion(main_node.follow_pose_at(0, ahead)["pos"], ahead)
	check.call(censer.visible, "censer_returns_when_hero_in_front")
	WudangGateVerify.freeze(wd_region, false)

	# 武当战斗棋盘也用这面道旗：进过这张图以后，它的材质仍要在全局表里，才会换季积雪
	var spare := Node3D.new()
	main_node.add_child(spare)
	var flag := GlbLoader.instantiate_kit_part("wd_pine_steps.glb", "WD_TaoBanner", spare, Vector3.ZERO)
	var flag_mats := 0
	var orphan: Array[String] = []
	var flag_parts := flag.find_children("*", "MeshInstance3D", true, false)
	flag_parts.append(flag)
	for fm in flag_parts:
		if not fm is MeshInstance3D or (fm as MeshInstance3D).mesh == null:
			continue
		for si in range((fm as MeshInstance3D).mesh.get_surface_count()):
			var sm := (fm as MeshInstance3D).get_active_material(si) as ShaderMaterial
			if sm != null and sm.shader.resource_path.contains("world_season"):
				flag_mats += 1
				if not GlbLoader.get_world_materials().has(sm):
					orphan.append(sm.resource_name)
	check.call(flag_mats > 0 and orphan.is_empty(), "battle_banners_still_follow_season", "%d mats, orphan=%s" % [flag_mats, orphan])
	spare.free()

	# 植被：够密，根都在地上
	var plants := 0
	var off: Array[String] = []
	for n in wd_region.find_children("Bed_*", "MultiMeshInstance3D", true, false):
		if wd_region.parts[1].is_ancestor_of(n) or wd_region.parts[2].is_ancestor_of(n): # 这两块由各自的门禁查
			continue
		var roots: PackedVector3Array = n.get_meta(PlantBeds.ROOTS_META)
		plants += roots.size()
		for q in roots:
			var gap := q.y - RegionWudangMountain.ground_mesh_height(Vector2(q.x, q.z))
			if gap > 0.02 or gap < -0.6:
				off.append(str(q))
	check.call(plants > 500 and off.is_empty(), "plant_beds_dense_and_grounded", "%d plants, off=%s" % [plants, off.slice(0, 5)])

	# 走进月洞门就是后院，防雪范围换成丹房廊下；走回来又换回大殿；左上角地名跟着变
	var inside: Vector3 = await main_node._push_direction(Vector3(13.4, 1.8, -12.8), Vector2(1.0, 0.0), 110)
	await tree.process_frame
	await tree.process_frame
	check.call(router.current_region_id == "S05_wudang_mountain" and inside.x > 16.0 and atmo.region_shelter_min.is_equal_approx(RegionWudangBack.SHELTER_MIN + RegionWudangBack.AT), "moon_gate_opens_to_back", "%s %s" % [inside, atmo.region_shelter_min])
	check.call(router.area_name("S05_wudang_mountain", inside) == "后院" and router.area_name("S05_wudang_mountain", Vector3(0.0, 0.0, 2.0)) == "太极广场" and router._shown_area == "后院", "area_names_follow_hero", router._shown_area)
	await main_node._push_direction(Vector3(17.0, 1.8, -12.8), Vector2(-1.0, 0.0), 110)
	await tree.process_frame
	await tree.process_frame
	check.call(atmo.region_shelter_min.is_equal_approx(RegionWudangMountain.SHELTER_MIN), "shelter_back_to_hall")

	# 10. 走下南石阶是半山平台，再往下是山门石阶，都不切图
	var down: Vector3 = await main_node._push_direction(Vector3(0.0, -0.5, 13.0), Vector2(0.0, 1.0), 420)
	check.call(router.current_region_id == "S05_wudang_mountain" and down.z > 28.0 and down.y < -2.5, "walk_down_past_landing", str(down))
	router.travel_to("T01_watertown_proto", "from_wudang", true)
	await tree.physics_frame
	await tree.process_frame

	check.call(router.current_region_id == "T01_watertown_proto" and router.active_region_node == null, "returned_to_t01_and_freed_wudang_node")
	check.call(main_node.get_node_or_null("Region_S05_WudangMountain") == null and atmo.region_world_materials == main_node.village_mats["world_materials"], "wudang_cleanup_zero_node_and_mat_leak")
	check.call(main_node.get_child_count() == baseline_children, "roundtrip_zero_child_count_leak", "before=%d after=%d" % [baseline_children, main_node.get_child_count()])
	check.call(atmo.get_season_name() == "SUMMER" and atmo.get_weather_name() == "CLEAR", "t01_atmosphere_restored_after_wudang")

	if failures.is_empty():
		print("[WD_VERIFY_PASS] All %d wudang checks passed!" % int(stats["passed"]))
		await tree.process_frame
		tree.quit(0)
	else:
		for f in failures:
			push_error("[WD_VERIFY_FAIL] " + f)
		print("[WD_VERIFY_FAIL] %d failures, %d passed" % [failures.size(), int(stats["passed"])])
		await tree.process_frame
		tree.quit(1)
