class_name LuoyangVerify
extends RefCounted
## 洛阳城（任务 #12）无头门禁 --verify-luoyang 和截图 --capture-luoyang=<png>[,<视角>]。
## 洛阳是 WorldRouter 区域 C01：门禁在主场景里切进城，查场景、交互、碰撞、镜头，再走南门出城、从黑风官道西端回城。

const C01 := "C01_luoyang_city"
const T02 := "T02_heifeng_road_proto"
const AUTUMN := Vector4(0.0, 0.0, 1.0, 0.0)
## 截图用的全景机位：拉远抬高、焦点带放宽，四座地标同框
const OVERVIEW_POS := Vector3(-1.5, 9.5, 21.0)
const OVERVIEW_TARGET := Vector3(0.5, 1.6, -3.5)


## 跟随预设（主场景 presets[0]）下侠客站在 hero 时的机位
static func follow_pose(main_node: Node3D, hero: Vector3) -> Dictionary:
	var p: Dictionary = main_node.presets[0]
	var look := hero + Vector3(0.0, float(p["look_h"]), 0.0)
	var pitch := deg_to_rad(float(p["pitch"]))
	var yaw := deg_to_rad(float(p["yaw"]))
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	return {"pos": look + dir * float(p["dist"]), "target": look}


static func _snap_follow(main_node: Node3D) -> void:
	main_node._on_preset_selected(0)
	main_node._snap_camera_to_preset(0)
	main_node._update_dof_focus()


static func setup_capture(main_node: Node3D, view: String) -> void:
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	router.travel_to(C01, "from_east_road", true)
	var city := router.active_region_node as RegionLuoyangCity
	var spots := {
		"board": Vector3(-6.4, 0.0, 0.1),
		"wuguan": Vector3(10.8, 0.0, -1.9),
		"inn": Vector3(RegionLuoyangCity.INN_X + 0.9, 0.0, -2.0),
		"south_gate": Vector3(0.0, 0.0, 12.0),
		"occluded": Vector3(0.3, 0.0, -0.5),
	}
	player.set_pose(spots.get(view, Vector3(-1.6, 0.0, 3.4)), 0, 0)
	_snap_follow(main_node)
	if view == "board":
		city.trigger_interaction("notice_board")
	elif view == "overview":
		main_node.cam_cur_pos = OVERVIEW_POS
		main_node.cam_cur_target = OVERVIEW_TARGET
		main_node.cam_cur_fov = 26.0
		main_node._apply_camera_immediate()
		var attrs := main_node.camera.attributes as CameraAttributesPractical
		var focus := OVERVIEW_POS.distance_to(OVERVIEW_TARGET)
		attrs.dof_blur_near_distance = focus - 9.0
		attrs.dof_blur_far_distance = focus + 12.0
		attrs.dof_blur_amount = 0.12
	elif view == "north_vista":
		# (a) 广场向北望远景、北门城楼、北墙敌楼与城外邙山天际线全景
		player.set_pose(Vector3(-1.0, 0.0, 3.2), 3, 0)
		main_node.cam_cur_pos = Vector3(1.5, 7.6, 17.5)
		main_node.cam_cur_target = Vector3(2.0, 5.2, -48.0)
		main_node.cam_cur_fov = 38.0
		main_node._apply_camera_immediate()
		var attrs := main_node.camera.attributes as CameraAttributesPractical
		attrs.dof_blur_near_distance = 12.0
		attrs.dof_blur_far_distance = 120.0
		attrs.dof_blur_amount = 0.06
	elif view == "south_vista":
		# (b) 广场向南望南大街新铺面与定鼎门（南门）城楼及嵩山远景全景
		player.set_pose(Vector3(0.0, 0.0, 4.2), 0, 0)
		main_node.cam_cur_pos = Vector3(-0.6, 5.6, -2.5)
		main_node.cam_cur_target = Vector3(0.0, 4.2, 34.0)
		main_node.cam_cur_fov = 40.0
		main_node._apply_camera_immediate()
		var attrs := main_node.camera.attributes as CameraAttributesPractical
		attrs.dof_blur_near_distance = 6.0
		attrs.dof_blur_far_distance = 120.0
		attrs.dof_blur_amount = 0.06
	elif view == "corner_willow":
		# (c) 城墙角楼与多样化民居/秋柳调色特写
		player.set_pose(Vector3(-12.0, 0.0, 1.0), 1, 0)
		main_node.cam_cur_pos = Vector3(-6.0, 13.5, 16.0)
		main_node.cam_cur_target = Vector3(-36.0, 6.2, -32.0)
		main_node.cam_cur_fov = 38.0
		main_node._apply_camera_immediate()
		var attrs := main_node.camera.attributes as CameraAttributesPractical
		attrs.dof_blur_near_distance = 10.0
		attrs.dof_blur_far_distance = 120.0
		attrs.dof_blur_amount = 0.05
	elif view == "follow_sky":
		# (d) 主角探索跟随视角下新天空与秋雾氛围图（略降俯角抬高地平线）
		player.set_pose(Vector3(1.5, 0.0, 2.2), 3, 0)
		main_node.cam_cur_pos = Vector3(3.2, 3.8, 13.2)
		main_node.cam_cur_target = Vector3(1.2, 3.4, -22.0)
		main_node.cam_cur_fov = 36.0
		main_node._apply_camera_immediate()
		var attrs := main_node.camera.attributes as CameraAttributesPractical
		attrs.dof_blur_near_distance = 8.0
		attrs.dof_blur_far_distance = 110.0
		attrs.dof_blur_amount = 0.08


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame

	var failures: Array[String] = []
	var stats := {"passed": 0, "total": 0}
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		stats["total"] = int(stats["total"]) + 1
		if ok:
			stats["passed"] = int(stats["passed"]) + 1
			print("[LY_OK] %s %s" % [label, detail])
		else:
			print("[LY_FAIL] %s %s" % [label, detail])
			failures.append(label)

	var player: PlayerController = main_node.player
	var router: WorldRouter = main_node.world_router
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	var baseline_children := main_node.get_child_count()
	var baseline_sun_rot: Vector3 = atmo.sun_light.rotation_degrees if atmo.sun_light != null else Vector3.ZERO
	var baseline_sun_e: float = atmo.sun_light.light_energy if atmo.sun_light != null else 0.0
	var baseline_sun_col: Color = atmo.sun_light.light_color if atmo.sun_light != null else Color.WHITE

	# 1. 通过 WorldRouter 进城：区域节点、高度表、翠湖场景和水面都让开
	check.call(router.validate_data().is_empty(), "world_regions_json_valid", str(router.validate_data()))
	router.travel_to(C01, "from_east_road", true)
	await tree.physics_frame
	await tree.process_frame
	var city := router.active_region_node as RegionLuoyangCity
	var water := main_node.get_node_or_null("Environment/CuihuWater") as Node3D
	var arch := main_node.get_node_or_null("Architecture") as Node3D
	check.call(router.current_region_id == C01 and city != null and city.get_parent() == main_node, "enter_c01_via_world_router", router.current_region_id)
	check.call(player.walkable_height_provider == Callable(RegionLuoyangCity, "sample_walkable_height") and not player.t01_native_interacts_enabled,
		"walkable_height_provider_is_luoyang")
	check.call(arch != null and not arch.visible and water != null and not water.visible, "t01_world_and_water_hidden_in_city")
	check.call(atmo.get_season_name() == "AUTUMN" and atmo.get_weather_name() == "CLEAR", "atmosphere_autumn_clear", "%s/%s" % [atmo.get_season_name(), atmo.get_weather_name()])

	# 2. 四座地标 + 布告栏 + 古井
	for id in ["inn", "shuyuan", "paifang", "wuguan", "notice_board", "well"]:
		var n: Node3D = city.landmark_nodes.get(id)
		var mi_count := 0
		if n != null:
			mi_count = n.find_children("*", "MeshInstance3D", true, false).size()
		check.call(n != null and mi_count > 0, "landmark_" + id, "meshes=%d" % mi_count)

	# 3. 补景：广场外有民居、城墙和三座城门，且都在可走区外
	var gates := 0
	for gname in ["SouthGate", "NorthGate", "EastGate"]:
		if city.backdrop_root.get_node_or_null(gname) != null:
			gates += 1
	var walls := 0
	var house_in_walk := false
	for c in city.backdrop_root.get_children():
		var n3 := c as Node3D
		if n3 == city.hills_root:
			continue
		if str(n3.scene_file_path).contains("ly_wall_seg") or str(n3.name).begins_with("LyWallSeg"):
			walls += 1
		if RegionLuoyangCity.sample_walkable_height(Vector2(n3.position.x, n3.position.z)) > -900.0 and not str(n3.name).contains("Gate"):
			house_in_walk = true
	check.call(city.backdrop_house_count >= 30 and gates == 3 and walls >= 20 and not house_in_walk, "backdrop_city_dressing",
		"houses=%d walls=%d gates=%d in_walk=%s" % [city.backdrop_house_count, walls, gates, str(house_in_walk)])

	# 3b. 任务 #17 远景细化专属断言：多样式民居/铺面、角楼、强化城门、远山天际线、秋日天空/雾色/防过曝秋柳
	var distinct_variants := city.backdrop_variant_counts.size()
	check.call(distinct_variants >= 5 and city.backdrop_house_count >= 40, "vista_house_shop_variants",
		"variants=%d counts=%s total=%d" % [distinct_variants, str(city.backdrop_variant_counts), city.backdrop_house_count])
	var corner_ok := true
	for tname in ["CornerTower_NW", "CornerTower_NE", "CornerTower_SW", "CornerTower_SE"]:
		var tn := city.backdrop_root.get_node_or_null(tname) as Node3D
		if tn == null or RegionLuoyangCity.sample_walkable_height(Vector2(tn.position.x, tn.position.z)) > -900.0:
			corner_ok = false
	check.call(corner_ok and city.backdrop_watchtower_count >= 4, "vista_watchtowers_present", "towers=%d" % city.backdrop_watchtower_count)
	var gate_plaques := 0
	for pair: Array in [["SouthGate", "SouthGate_Plaque"], ["NorthGate", "NorthGate_Plaque"], ["EastGate", "EastGate_Plaque"]]:
		var gn := city.backdrop_root.get_node_or_null(str(pair[0]))
		if gn != null and gn.get_node_or_null(str(pair[1])) != null:
			gate_plaques += 1
	check.call(city.backdrop_gate_detail_count == 3 and gate_plaques == 3, "vista_detailed_gates_present",
		"detailed=%d plaques=%d" % [city.backdrop_gate_detail_count, gate_plaques])
	var hill_quads := {"N": false, "S": false, "E": false, "W": false}
	var hill_in_walk := false
	if city.hills_root != null:
		for hc in city.hills_root.get_children():
			var hn := hc as Node3D
			if hn.position.z < -55.0: hill_quads["N"] = true
			if hn.position.z > 40.0: hill_quads["S"] = true
			if hn.position.x > 60.0: hill_quads["E"] = true
			if hn.position.x < -60.0: hill_quads["W"] = true
			if RegionLuoyangCity.sample_walkable_height(Vector2(hn.position.x, hn.position.z)) > -900.0:
				hill_in_walk = true
	check.call(city.backdrop_hill_count >= 8 and hill_quads["N"] and hill_quads["S"] and hill_quads["E"] and hill_quads["W"] and not hill_in_walk,
		"vista_distant_hills_skyline", "hills=%d quads=%s in_walk=%s" % [city.backdrop_hill_count, str(hill_quads), str(hill_in_walk)])
	var w_env := main_node.world_env.environment as Environment
	check.call(w_env.fog_density < 0.008 and w_env.glow_hdr_threshold >= 1.20 and main_node.camera.far >= 160.0,
		"vista_autumn_sky_fog_tuned", "fog=%.4f glow_thr=%.2f far=%.1f" % [w_env.fog_density, w_env.glow_hdr_threshold, main_node.camera.far])
	var exp_sun_col: Color = RegionLuoyangCity.LUOYANG_ENV_OVERRIDE["sun_color"]
	var exp_sun_e: float = float(RegionLuoyangCity.LUOYANG_ENV_OVERRIDE["sun_energy"])
	var exp_sun_rot: Vector3 = RegionLuoyangCity.LUOYANG_ENV_OVERRIDE["sun_rot_deg"]
	var sun_col_ok := atmo.sun_light != null and absf(atmo.sun_light.light_color.r - exp_sun_col.r) < 0.03 and absf(atmo.sun_light.light_color.g - exp_sun_col.g) < 0.03 and absf(atmo.sun_light.light_color.b - exp_sun_col.b) < 0.03
	var sun_e_ok := atmo.sun_light != null and absf(atmo.sun_light.light_energy - exp_sun_e) < 0.08
	var sun_rot_ok := atmo.sun_light != null and atmo.sun_light.rotation_degrees.distance_to(exp_sun_rot) < 0.5
	check.call(sun_col_ok and sun_e_ok and sun_rot_ok, "vista_sun_override_applied",
		"e=%.3f(exp %.2f) col=%s(exp %s) rot=%s" % [
			atmo.sun_light.light_energy, exp_sun_e,
			str(atmo.sun_light.light_color), str(exp_sun_col),
			str(atmo.sun_light.rotation_degrees)])
	# 验证战斗模式退让：进城后切入战斗应暂时退回默认光照，退出战斗再恢复洛阳覆盖
	atmo.set_battle_mode(true)
	var battle_yield_ok := absf(atmo.sun_light.light_energy - 1.65) < 0.08 and atmo.sun_light.rotation_degrees.distance_to(baseline_sun_rot) < 0.5
	atmo.set_battle_mode(false)
	var battle_restore_ok := absf(atmo.sun_light.light_energy - exp_sun_e) < 0.08 and atmo.sun_light.rotation_degrees.distance_to(exp_sun_rot) < 0.5
	check.call(battle_yield_ok and battle_restore_ok, "vista_env_override_yields_in_battle",
		"yield=%s restore=%s" % [str(battle_yield_ok), str(battle_restore_ok)])
	var shared_willow_ok := true
	for vm in GlbLoader.get_vegetation_materials():
		if vm != null and vm.resource_name.to_lower().contains("willow_leaves") and not vm.resource_name.contains("_ly_dim"):
			var c: Color = vm.get_shader_parameter("albedo_color")
			if c.r < 0.90:
				shared_willow_ok = false
	check.call(shared_willow_ok and city._local_willow_mat != null and city.region_veg_mats.has(city._local_willow_mat),
		"vista_willow_deglare_isolated", "shared_ok=%s local=%s" % [str(shared_willow_ok), str(city._local_willow_mat != null)])

	# 4. 匾额、像素密度、点采样、秋季权重
	var plaque_found := {}
	var linear_found := ""
	for n in city.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in range(mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var mat := mi.get_active_material(s)
			if mat != null and mat.resource_name.begins_with("ly_plaque_"):
				plaque_found[mat.resource_name] = true
			var sm := mat as StandardMaterial3D
			if sm != null and sm.albedo_texture != null and sm.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
				linear_found = sm.resource_name
	check.call(plaque_found.size() >= 5, "plaque_materials_present", str(plaque_found.keys()))
	check.call(linear_found == "" and main_node._count_linear_filtered_world_mats(city) == 0, "textures_nearest_filter", linear_found)
	var report := PixelDensityAudit.collect(city)
	var bad: Array[String] = []
	var ly_rows := 0
	for key: String in report:
		var e: Dictionary = report[key]
		if str(e["tex"]).get_file().begins_with("ly_"):
			ly_rows += 1
		var ratio := float(e["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			bad.append("%s=%.2f" % [key, ratio])
	check.call(ly_rows >= 8 and bad.is_empty(), "pixel_density_in_range", "ly_textures=%d bad=%s" % [ly_rows, str(bad)])
	var season_ok := not city.region_world_mats.is_empty()
	for m in city.region_world_mats:
		if m.get_shader_parameter("season_weights") != AUTUMN:
			season_ok = false
	check.call(season_ok and atmo.region_world_materials.size() == city.region_world_mats.size(), "autumn_season_driven_by_atmosphere", "mats=%d" % city.region_world_mats.size())

	# 5. 交互点：对话管理器出 [E] 提示，真实按键打开 / 收起对白
	for it: Dictionary in RegionLuoyangCity.INTERACTIONS:
		check.call(city.find_interaction_at(it["pos"]) == str(it["id"]), "interaction_" + str(it["id"]))
	player.set_pose(Vector3(-6.9, 0.0, -0.2), 0, 0)
	await tree.process_frame
	await tree.process_frame
	var near := dq.get_nearest_interactable()
	check.call(str(near.get("type", "")) == "region_point" and str(near.get("prompt", "")).contains("布告") and dq._last_prompt_text.contains("布告"),
		"notice_board_prompt", dq._last_prompt_text)
	for pt: Array in [["notice_board", Vector3(-6.9, 0.0, -0.2)], ["inn", Vector3(RegionLuoyangCity.INN_X, 0.0, -2.4)], ["wuguan", Vector3(11.5, 0.0, -2.2)]]:
		player.set_pose(pt[1], 0, 0)
		await tree.process_frame
		await tree.process_frame
		_press_e(main_node)
		await tree.process_frame
		var opened: bool = city.is_dialog_open() and city.dialog_lbl.text != "" and city.last_triggered == str(pt[0])
		var text: String = city.dialog_lbl.text
		_press_e(main_node)
		await tree.process_frame
		check.call(opened and not city.is_dialog_open(), "key_e_opens_dialog_" + str(pt[0]), text.left(16))
		if str(pt[0]) == "notice_board":
			check.call(text.contains("黑风寨"), "notice_board_dialog_lists_bounty")
	player.set_pose(Vector3(-1.2, 0.0, 3.4), 0, 0)
	await tree.process_frame
	await tree.process_frame
	check.call(dq.get_nearest_interactable().is_empty() and dq._last_prompt_text == "", "no_prompt_in_open_plaza")
	# 6. world_regions.json 契约：脚本路径、出生点在可走区、南门出城口和 T02 西端路碑互通
	var c01: Dictionary = router.get_region_data(C01)
	var t02: Dictionary = router.get_region_data(T02)
	var spawns_walkable := true
	for sid: String in (c01.get("spawns", {}) as Dictionary):
		var pa: Array = (c01["spawns"][sid] as Dictionary)["pos"]
		if RegionLuoyangCity.sample_walkable_height(Vector2(float(pa[0]), float(pa[2]))) < -900.0:
			spawns_walkable = false
	var south_portal: Dictionary = {}
	for pd: Dictionary in c01.get("portals", []):
		if str(pd["portal_id"]) == "portal_south_gate_to_heifeng":
			south_portal = pd
	var west_portal: Dictionary = {}
	for pd: Dictionary in t02.get("portals", []):
		if str(pd["target_region"]) == C01:
			west_portal = pd
	check.call(str(c01.get("scene_path", "")) == (RegionLuoyangCity as Script).resource_path and spawns_walkable
		and bool(south_portal.get("enabled", false)) and str(south_portal.get("target_spawn", "")) == "from_west" and (t02["spawns"] as Dictionary).has("from_west")
		and bool(west_portal.get("enabled", false)) and str(west_portal.get("target_spawn", "")) == "from_east_road",
		"world_regions_contract", "scene=%s" % str(c01.get("scene_path", "")))

	# 7. 碰撞：从广场朝每座建筑正面走，都会被挡在门口；出生点脚下有地面
	var space := main_node.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0.0, 5.0, 10.5), Vector3(0.0, -2.0, 10.5), CollisionBuilder.LAYER_LOWER))
	check.call(not hit.is_empty() and absf((hit["position"] as Vector3).y) < 0.05, "spawn_has_ground", str(hit.get("position", "none")))
	for probe: Array in [["inn", Vector3(RegionLuoyangCity.INN_X, 0.0, -1.5)], ["shuyuan", Vector3(-3.0, 0.0, -1.0)],
			["wuguan", Vector3(11.5, 0.0, -1.0)], ["notice_board", Vector3(-6.9, 0.0, 0.2)], ["well", Vector3(-0.08, 0.0, 3.0)],
			["paifang_column", Vector3(5.4, 0.0, -2.0)]]:
		var reached: Vector3 = await main_node._push_direction(probe[1], Vector2(0.0, -1.0), 180)
		var front_z := city._front_limit(str(probe[0]).trim_suffix("_column"))
		var moved := (probe[1] as Vector3).z - reached.z
		check.call(reached.z > front_z and moved > 0.3, "collision_blocks_" + str(probe[0]), "moved %.2f, stopped z=%.2f limit=%.2f" % [moved, reached.z, front_z])
	var east: Vector3 = await main_node._push_direction(Vector3(12.0, 0.0, 3.0), Vector2(1.0, 0.0), 240)
	check.call(east.x < RegionLuoyangCity.PLAZA_MAX.x + 0.1 and east.x > 14.0, "collision_plaza_east_bound", "x=%.2f" % east.x)
	var free_walk: Vector3 = await main_node._push_direction(Vector3(-8.0, 0.0, 3.0), Vector2(1.0, 0.0), 90)
	check.call(free_walk.x > -5.5, "plaza_open_walkable", "x=%.2f" % free_walk.x)

	# 8. 镜头：跟随预设看向侠客；区域景深覆盖让焦点带够宽
	player.set_pose(Vector3(-1.2, 0.0, 3.4), 0, 0)
	_snap_follow(main_node)
	var cam: Camera3D = main_node.camera
	var to_player := (player.position + Vector3(0.0, 1.1, 0.0) - cam.global_position).normalized()
	check.call((-cam.global_transform.basis.z).dot(to_player) > 0.995, "camera_follows_player")
	var attrs := cam.attributes as CameraAttributesPractical
	var focus := cam.global_position.distance_to(player.position + Vector3(0.0, 1.1, 0.0))
	check.call(attrs.dof_blur_far_distance - focus >= RegionLuoyangCity.DOF_MIN_FAR_MARGIN and focus - attrs.dof_blur_near_distance >= RegionLuoyangCity.DOF_MIN_NEAR_MARGIN
		and attrs.dof_blur_amount <= RegionLuoyangCity.DOF_MAX_AMOUNT, "dof_focus_band_wide_enough",
		"near=%.1f focus=%.1f far=%.1f amount=%.2f" % [attrs.dof_blur_near_distance, focus, attrs.dof_blur_far_distance, attrs.dof_blur_amount])

	# 9. 被遮挡时的剪影 + 补景不挡镜头
	var occl := city.scan_occluded_spots(func(h: Vector3) -> Dictionary: return follow_pose(main_node, h), 1.0)
	var occl_by := {}
	var house_block := 0
	for o: Array in occl:
		occl_by[o[1]] = int(occl_by.get(o[1], 0)) + 1
		if str(o[1]).begins_with("backdrop:") and not str(o[1]).contains("willow") and not str(o[1]).contains("bamboo"):
			house_block += 1
	print("[LY_INFO] occluded_spots=%d by=%s" % [occl.size(), str(occl_by)])
	check.call(house_block == 0, "backdrop_houses_never_block_camera", "blocked=%d" % house_block)
	var sm := player.sprite_mat
	# 停住侠客动画，换一个帧号，等剪影在下一帧自己同步过去
	player.set_physics_process(false)
	player.set_process(false)
	sm.set_shader_parameter("frame_coords", Vector2(2.0, 1.0))
	await tree.process_frame
	await tree.process_frame
	var sil := city.silhouette
	var synced: bool = sil != null and sm.next_pass == sil.silhouette_mat \
		and sil.silhouette_mat.get_shader_parameter("frame_coords") == sm.get_shader_parameter("frame_coords") \
		and sil.silhouette_mat.get_shader_parameter("albedo_tex") == sm.get_shader_parameter("albedo_tex")
	check.call(synced and sil.silhouette_mat.shader.code.contains("depth_test_inverted"), "hero_occlusion_silhouette", "frame=%s" % str(sil.silhouette_mat.get_shader_parameter("frame_coords")))

	player.set_physics_process(true)
	player.set_process(true)

	# 10. 战斗切换：区域跟着藏起来再恢复
	router.set_active_explore_visible(false)
	var hidden_ok := not city.visible
	router.set_active_explore_visible(true)
	check.call(hidden_ok and city.visible, "battle_hide_restore_city")

	# 11. 南门出城 → 黑风官道西端；剪影随区域释放；从 T02 西端路碑回城
	player.set_pose(Vector3(0.0, 0.0, 12.6), 0, 0)
	await tree.process_frame
	var gate := dq.get_nearest_interactable()
	check.call(str(gate.get("type", "")) == "portal" and str(gate.get("id", "")) == "portal_south_gate_to_heifeng", "south_gate_portal_prompt", str(gate.get("prompt", "")))
	dq.try_interact_nearby(true)
	await tree.physics_frame
	await tree.process_frame
	var t02_from_west: Array = (t02["spawns"]["from_west"] as Dictionary)["pos"]
	check.call(router.current_region_id == T02 and player.position.distance_to(Vector3(float(t02_from_west[0]), float(t02_from_west[1]), float(t02_from_west[2]))) < 0.05,
		"south_gate_travels_to_t02_west_end", "%s %s" % [router.current_region_id, str(player.position)])
	check.call(sm.next_pass == null and water.visible, "leaving_city_frees_silhouette_and_restores_water")
	player.set_pose(Vector3(-15.70, 0.65, 1.50), 1, 0)
	await tree.physics_frame
	await tree.process_frame
	dq.try_interact_nearby(true)
	await tree.physics_frame
	await tree.process_frame
	check.call(router.current_region_id == C01 and router.active_region_node is RegionLuoyangCity and player.position.distance_to(Vector3(0.0, 0.0, 10.5)) < 0.05,
		"t02_west_signpost_returns_to_city", str(player.position))

	# 12. 回翠湖，来回切不漏节点
	router.travel_to("T01_watertown_proto", "default", true)
	await tree.process_frame
	router.travel_to(C01, "plaza", true)
	await tree.process_frame
	router.travel_to("T01_watertown_proto", "default", true)
	await tree.process_frame
	var sun_restored := atmo.sun_light != null \
		and atmo.sun_light.rotation_degrees.distance_to(baseline_sun_rot) < 0.5 \
		and absf(atmo.sun_light.light_energy - baseline_sun_e) < 0.08 \
		and absf(atmo.sun_light.light_color.r - baseline_sun_col.r) < 0.03 \
		and absf(atmo.sun_light.light_color.g - baseline_sun_col.g) < 0.03 \
		and absf(atmo.sun_light.light_color.b - baseline_sun_col.b) < 0.03
	check.call(router.active_region_node == null and arch.visible and water.visible and main_node.get_child_count() == baseline_children
		and main_node.world_env.environment.glow_hdr_threshold < 1.1 and main_node.camera.far < 140.0 and sun_restored,
		"roundtrip_zero_node_leak", "before=%d after=%d glow_thr=%.2f far=%.1f sun_e=%.2f(base %.2f) sun_rot=%s(base %s)" % [
			baseline_children, main_node.get_child_count(),
			main_node.world_env.environment.glow_hdr_threshold, main_node.camera.far,
			atmo.sun_light.light_energy, baseline_sun_e,
			str(atmo.sun_light.rotation_degrees), str(baseline_sun_rot)])

	if failures.is_empty():
		print("[LUOYANG_VERIFY_PASS] All %d luoyang city checks passed!" % int(stats["total"]))
		await tree.process_frame
		tree.quit(0)
	else:
		print("[LUOYANG_VERIFY_FAIL] %d/%d passed, failed: %s" % [int(stats["passed"]), int(stats["total"]), str(failures)])
		await tree.process_frame
		tree.quit(1)


static func _press_e(main_node: Node3D) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.physical_keycode = KEY_E
	ev.pressed = true
	main_node.get_viewport().push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	main_node.get_viewport().push_input(up)
