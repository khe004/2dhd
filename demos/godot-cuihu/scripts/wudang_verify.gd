class_name WudangVerify
extends RefCounted

## 看板 #13 自动化无头门禁：--verify-wudang
## 校验 S05_wudang_mountain 双向切图（T01↔S05）、五大区域（九曲松道/太极广场/玉虚宫/丹房/悬崖静室）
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

	# 1. All 5 Wudang GLBs exist and load cleanly
	var glbs_ok := true
	for gn in ["wd_yuxu_hall.glb", "wd_taiji_plaza.glb", "wd_alchemy_room.glb", "wd_cliff_pavilion.glb", "wd_pine_steps.glb"]:
		if GlbLoader.load_scene(gn) == null:
			glbs_ok = false
			print("[WD_FAIL] missing GLB: " + gn)
	check.call(glbs_ok, "all_5_wudang_glbs_loadable")

	# 2. T01 Wudang portal exists safely clear of BankWestCap & West Heifeng portal, and carries debug metadata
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
	var near_p := dq.get_nearest_interactable()
	check.call(str(near_p.get("type", "")) == "portal" and str(near_p.get("id", "")) == "portal_to_wudang", "t01_wudang_portal_detected", str(near_p.get("prompt", "")))

	check.call(dq.try_interact_nearby(true), "travel_to_wudang_triggered")
	await tree.physics_frame
	await tree.process_frame

	# 石碑先到山门（看板 #52，走上石阶切图由 --verify-wudang-gate 管），再上到这张图
	check.call(router.current_region_id == "S05_wudang_gate", "cuihu_leads_to_gate_map", router.current_region_id)
	router.travel_to("S05_wudang_mountain", "from_mountain_gate", true)
	await tree.physics_frame
	await tree.process_frame
	check.call(router.current_region_id == "S05_wudang_mountain" and router.active_region_node != null, "arrived_in_s05_wudang_mountain")
	check.call(player.position.distance_to(RegionWudangMountain.SPAWN_GATE_POS) < 0.08, "wudang_gate_spawn_pos", str(player.position))
	check.call(atmo.get_season_name() == "SPRING" and atmo.get_weather_name() == "MISTY", "wudang_default_spring_misty", "%s/%s" % [atmo.get_season_name(), atmo.get_weather_name()])
	if main_node.audio_manager != null:
		check.call(main_node.audio_manager.resolved_region_id != "", "wudang_audio_fallback_no_error", main_node.audio_manager.resolved_region_id)

	# 4. Dry shelter exclusion box registered on AtmosphereSystem for Yuxu Hall
	check.call(atmo.region_shelter_min.distance_to(RegionWudangMountain.YUXU_SHELTER_MIN) < 0.05 and atmo.region_shelter_max.distance_to(RegionWudangMountain.YUXU_SHELTER_MAX) < 0.05, "wudang_yuxu_shelter_box_active")
	# Cycle to WINTER SNOW and confirm shelter box uniform persists on region world materials
	atmo.set_atmosphere_from_names("WINTER", "PRECIP", false, true)
	var shelter_persists := not atmo.region_world_materials.is_empty()
	for wm in atmo.region_world_materials:
		var smin: Variant = wm.get_shader_parameter("shelter_min")
		if not (smin is Vector3) or (smin as Vector3).distance_to(RegionWudangMountain.YUXU_SHELTER_MIN) > 0.05:
			shelter_persists = false
	check.call(shelter_persists, "winter_snow_preserves_yuxu_shelter_box")
	atmo.set_atmosphere_from_names("SPRING", "MISTY", false, true)

	# 5. Facilities anchors present in world_regions.json (4 required facilities)
	var wd_data := router.get_region_data("S05_wudang_mountain")
	var fac_list: Array = wd_data.get("facilities", [])
	var fac_anchors: Array = wd_data.get("facility_anchors", [])
	check.call(fac_list.has("sect_hall") and fac_list.has("alchemy_room") and fac_list.has("taiji_courtyard") and fac_list.has("meditation_room") and fac_anchors.size() == 4, "wudang_4_facility_anchors_present", "anchors=%d" % fac_anchors.size())

	# 6. Five-zone walkable height samples (smoothly ascending & grounded!)
	var h_gate := RegionWudangMountain.sample_walkable_height(Vector2(0.0, 10.1))
	var h_mid_step := RegionWudangMountain.sample_walkable_height(Vector2(0.0, 6.6))
	var h_taiji := RegionWudangMountain.sample_walkable_height(Vector2(0.0, 0.0))
	var h_yuxu_fc := RegionWudangMountain.sample_walkable_height(Vector2(0.0, -7.25))
	var h_yuxu_porch := RegionWudangMountain.sample_walkable_height(Vector2(0.0, -10.0))
	var h_alchemy := RegionWudangMountain.sample_walkable_height(Vector2(10.0, 1.02))
	var h_pavilion := RegionWudangMountain.sample_walkable_height(Vector2(-9.8, 0.2))
	var h_void := RegionWudangMountain.sample_walkable_height(Vector2(-15.0, 8.0))
	check.call(
		absf(h_gate - 0.65) < 0.02
		and h_mid_step > 0.85 and h_mid_step < 1.05
		and absf(h_taiji - 1.25) < 0.02
		and absf(h_yuxu_fc - 2.00) < 0.02
		and absf(h_yuxu_porch - 2.72) < 0.02
		and absf(h_alchemy - 1.60) < 0.02
		and absf(h_pavilion - 1.56) < 0.02
		and h_void < -900.0,
		"five_zone_walkable_heights_accurate",
		"gate=%.2f step=%.2f tj=%.2f yx=%.2f porch=%.2f alch=%.2f pav=%.2f" % [h_gate, h_mid_step, h_taiji, h_yuxu_fc, h_yuxu_porch, h_alchemy, h_pavilion]
	)

	# 7. Landmark nodes present inside Region_S05_WudangMountain
	var lm := router.active_region_node.get_node_or_null("WudangLandmarks")
	var lm_ok := lm != null \
		and lm.get_node_or_null("WD_TaijiPlaza") != null \
		and lm.get_node_or_null("WD_YuxuHall") != null \
		and lm.get_node_or_null("WD_AlchemyRoom") != null \
		and lm.get_node_or_null("WD_CliffPavilion") != null \
		and lm.get_node_or_null("WD_GatePaifang") != null
	check.call(lm_ok, "all_5_landmarks_instantiated_in_scene")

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

	# 9. Physics collision checks (no falloff, no clipping into hall wall / cauldron / cliff edge)
	var gate_back_end: Vector3 = await main_node._push_direction(Vector3(0.0, 0.65, 13.0), Vector2(0.0, 1.0), 28)
	check.call(gate_back_end.z <= 13.62, "collision_gate_back_cap", "z=%.3f" % gate_back_end.z)

	var yuxu_wall_end: Vector3 = await main_node._push_direction(Vector3(0.0, 2.72, -10.2), Vector2(0.0, -1.0), 28)
	check.call(yuxu_wall_end.z >= -11.08, "collision_yuxu_front_wall", "z=%.3f" % yuxu_wall_end.z)

	var cauldron_end: Vector3 = await main_node._push_direction(Vector3(10.0, 1.60, 2.15), Vector2(0.0, -1.0), 28)
	check.call(cauldron_end.z >= 1.85, "collision_alchemy_cauldron", "z=%.3f" % cauldron_end.z)

	var cliff_west_end: Vector3 = await main_node._push_direction(Vector3(-11.4, 1.56, 0.2), Vector2(-1.0, 0.0), 28)
	check.call(cliff_west_end.x >= -12.06, "collision_cliff_pavilion_west_guard", "x=%.3f" % cliff_west_end.x)

	var cliff_south_end: Vector3 = await main_node._push_direction(Vector3(-9.8, 1.56, 1.8), Vector2(0.0, 1.0), 28)
	check.call(cliff_south_end.z <= 2.46, "collision_cliff_pavilion_south_guard", "z=%.3f" % cliff_south_end.z)

	# 9b. 默认跟随镜头：山门挡住侠客时淡出（影子保留），走到门前恢复；全山能走的地方上半身都看得见
	var wd_region := router.active_region_node as RegionWudangMountain
	wd_region.set_process(false)
	var wd_gate := wd_region.find_child("WD_GatePaifang", true, false) as Node3D
	var taiji := Vector3(0.0, 1.25, 0.6)
	wd_region.sync_camera_occlusion(main_node.follow_pose_at(0, taiji)["pos"], taiji)
	check.call(not wd_gate.visible and wd_region.get_occluder_fader().has_shadow_stand_in("WD_GatePaifang"), "gate_yields_at_taiji_and_keeps_shadow")
	var front := Vector3(0.0, 0.65, 12.8)
	wd_region.sync_camera_occlusion(main_node.follow_pose_at(0, front)["pos"], front)
	check.call(wd_gate.visible, "gate_returns_when_hero_in_front")
	var solid: Array[Dictionary] = []
	for mi in wd_region.find_children("*", "MeshInstance3D", true, false):
		var se := OccluderFader.build_entry(mi.name, mi as Node3D)
		if not se.is_empty():
			solid.append(se)
	var spots := 0
	var hidden_spots: Array[String] = []
	for gx in range(-12, 14):
		for gz in range(-11, 14):
			var gy := RegionWudangMountain.sample_walkable_height(Vector2(gx, gz))
			if gy < -900.0:
				continue
			spots += 1
			var hero := Vector3(gx, gy, gz)
			var cam_p: Vector3 = main_node.follow_pose_at(0, hero)["pos"]
			wd_region.sync_camera_occlusion(cam_p, hero)
			var d := hero + Vector3(0.0, 1.0, 0.0) - cam_p
			for se: Dictionary in solid:
				if (se["node"] as Node3D).is_visible_in_tree() and OccluderFader.ray_hits_entry(cam_p, d.normalized(), d.length(), se):
					hidden_spots.append("%d,%d:%s" % [gx, gz, se["id"]])
					break
	check.call(spots > 100 and hidden_spots.size() <= 3, "follow_cam_hero_visible_everywhere", "spots=%d hidden=%s" % [spots, str(hidden_spots)])
	wd_region.get_occluder_fader().restore_all()
	wd_region.set_process(true)

	# 10. Return portal S05_wudang_mountain -> T01_watertown_proto & zero leak verification
	player.set_pose(RegionWudangMountain.RETURN_PORTAL_POS, 0, 0)
	await tree.physics_frame
	await tree.process_frame
	var near_ret := dq.get_nearest_interactable()
	check.call(str(near_ret.get("id", "")) == "portal_wudang_return_hub", "wudang_return_portal_detected", str(near_ret.get("prompt", "")))
	check.call(dq.try_interact_nearby(true) and router.current_region_id == "S05_wudang_gate", "return_leads_to_gate_map", router.current_region_id)
	router.travel_to("T01_watertown_proto", "from_wudang", true)
	await tree.physics_frame
	await tree.process_frame

	check.call(router.current_region_id == "T01_watertown_proto" and router.active_region_node == null, "returned_to_t01_and_freed_wudang_node")
	check.call(main_node.get_node_or_null("Region_S05_WudangMountain") == null and atmo.region_world_materials.is_empty(), "wudang_cleanup_zero_node_and_mat_leak")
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
