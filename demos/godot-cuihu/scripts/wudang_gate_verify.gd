class_name WudangGateVerify
extends RefCounted

## 看板 #52 无头门禁：--verify-wudang-gate
## 从翠湖进山门、走路切图（上山 / 下山都不用按键）、脚下高度、碰撞、跟随镜头不被挡、切图不漏节点。

const REGION := "S05_wudang_gate"


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[WUDANG_GATE_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[WUDANG_GATE_FAIL] %s %s" % [label, detail])
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	var env := main_node.get_node("Environment")
	check.call(router.validate_data().is_empty(), "regions_json_valid", str(router.validate_data()))
	var children := main_node.get_child_count()

	# 1. 翠湖石碑 [E] 进山门
	player.set_pose(Vector3(-7.80, 0.67, 2.38), 1, 0)
	await tree.physics_frame
	check.call(main_node.dialogue_quest_manager.try_interact_nearby(true) and router.current_region_id == REGION, "enter_from_cuihu", router.current_region_id)
	var region := router.active_region_node as RegionWudangGate
	check.call(region != null and region.find_child("WG_Paifang", true, false) != null and region.find_child("WG_Shelter", true, false) != null, "landmarks_built")
	check.call(not (env.get_node("CuihuWater") as Node3D).visible, "no_water_around_gate")
	for _i in range(10):
		await tree.physics_frame
	check.call(router.current_region_id == REGION and not router.is_transition_busy(), "arrival_does_not_bounce_back")

	# 首次进图：石头、牌坊、院墙、草都登记过，换季积雪和风都跟得上；不带翠湖茶楼的防雪范围
	var atmo0: AtmosphereSystem = main_node.atmosphere_system
	check.call(atmo0.get_season_name() == "SUMMER" and atmo0.get_weather_name() == "CLEAR", "default_summer_clear")
	atmo0.set_atmosphere_from_names("WINTER", "PRECIP", false, true)
	await tree.process_frame
	await tree.process_frame
	var au := season_audit(region, atmo0, ["WG_Rock", "Kit_", "WG_Paifang", "WG_Wall", "WG_Lamp", "WG_Shelter"], 900.0)
	var paving := MountainKit.paving_audit(region)
	check.call(int(paving["cells"]) > 60 and (paving["weeds"] as Array).is_empty() and (paving["holes"] as Array).is_empty(), "paving_clean_and_whole", "%d cells, weeds=%s holes=%s" % [paving["cells"], (paving["weeds"] as Array).slice(0, 6), (paving["holes"] as Array).slice(0, 6)])
	check.call(int(au["checked"]) > 40 and (au["stale"] as Array).is_empty(), "all_stone_follows_season_on_first_visit", "%d surfaces, stale=%s" % [au["checked"], (au["stale"] as Array).slice(0, 6)])
	var grass := CragFlora.material()
	check.call(atmo0.region_veg_materials.has(grass) and grass.get_shader_parameter("wind_phase") != null and float(grass.get_shader_parameter("snow_amount")) > 0.1, "grass_gets_wind_and_snow", str(grass.get_shader_parameter("wind_phase")))
	atmo0.set_atmosphere_from_names("SUMMER", "CLEAR", false, true)

	# 2. 脚下高度：和石阶同一套数，走一步不超过 0.2 米
	var worst := 0.0
	var z := 18.0
	var prev := RegionWudangGate.sample_walkable_height(Vector2(0.0, z))
	while z > RegionWudangGate.STAIR_WALK_END:
		z -= 0.1
		var y := RegionWudangGate.sample_walkable_height(Vector2(0.0, maxf(z, RegionWudangGate.STAIR_WALK_END)))
		worst = maxf(worst, absf(y - prev))
		prev = y
	check.call(worst < 0.2 and prev > 1.2, "walk_height_continuous", "max step %.3f, top %.2f" % [worst, prev])

	# 3. 碰撞：院墙、牌坊两侧间、草地边界、守门弟子都挡得住
	for c: Array in [
		["wall_west", Vector3(-11.0, 0.0, 1.6), Vector2(0.0, -1.0), "z", 0.1],
		["side_bay", Vector3(3.55, 0.06, 2.2), Vector2(0.0, -1.0), "z", -0.2],
		["guard", Vector3(-3.3, 0.06, 2.6), Vector2(0.0, -1.0), "z", 1.1],
		["edge_east", Vector3(16.2, 0.0, 6.0), Vector2(1.0, 0.0), "-x", 17.3],
		["edge_south", Vector3(-6.0, 0.0, 18.2), Vector2(0.0, 1.0), "-z", 19.3],
	]:
		var e: Vector3 = await main_node._push_direction(c[1], c[2], 60)
		var ok: bool = e.z >= c[4] if c[3] == "z" else (e.x <= c[4] if c[3] == "-x" else e.z <= c[4])
		check.call(ok and e.y > -0.5, "blocked_" + String(c[0]), str(e))
	check.call(router.current_region_id == REGION, "still_in_gate_region")

	# 4. 默认跟随镜头：能走的地方都看得见侠客
	region.set_process(false)
	var solid: Array[Dictionary] = []
	for mi in region.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name) in ["GateGround", "KitWedge"] or String(mi.name).begins_with("WG_Guard") or String(mi.name).begins_with("WG_Mist") or String(mi.name).begins_with("@MeshInstance3D"):
			continue
		var se := OccluderFader.build_entry(mi.name, mi as Node3D)
		if not se.is_empty():
			solid.append(se)
	var hidden: Array[String] = []
	var spots := 0
	for gx in range(-16, 17, 2):
		for gz in range(-6, 19, 2):
			var px := float(gx) if gz >= 0 else float(gx) * 0.12
			var gy := RegionWudangGate.sample_walkable_height(Vector2(px, gz))
			# z = 0 只有门洞能站人；z = -6 已经过了切图点
			if gy < -900.0 or gz < -4 or (gz == 0 and absf(px) > 1.9):
				continue
			spots += 1
			var hero := Vector3(px, gy, gz)
			var cam: Vector3 = main_node.follow_pose_at(0, hero)["pos"]
			region.sync_camera_occlusion(cam, hero)
			var v := hero + Vector3(0.0, 1.0, 0.0) - cam
			for se: Dictionary in solid:
				if (se["node"] as Node3D).is_visible_in_tree() and OccluderFader.ray_hits_entry(cam, v.normalized(), v.length(), se):
					hidden.append("%.1f,%d:%s" % [px, gz, se["id"]])
					break
	check.call(spots > 100 and hidden.size() <= 3, "hero_visible_everywhere", "spots=%d hidden=%s" % [spots, hidden])
	region.get_occluder_fader().restore_all()
	region.set_process(true)

	# 植被：够密，根都在地上，不长在路和石坪上
	var plants := 0
	var off: Array[String] = []
	for n in region.find_children("Bed_*", "MultiMeshInstance3D", true, false):
		var roots: PackedVector3Array = n.get_meta(PlantBeds.ROOTS_META)
		plants += roots.size()
		for q in roots:
			var gap := q.y - RegionWudangGate.ground_mesh_height(Vector2(q.x, q.z))
			if gap > 0.02 or gap < -0.6 or (absf(q.x) < 2.6 and q.z < 9.0) or GroundBlend.path_distance(Vector2(q.x, q.z), RegionWudangGate.PATHS) < 0.2:
				off.append(str(q))
	check.call(plants > 400 and off.is_empty(), "plant_beds_dense_and_grounded", "%d plants, off=%s" % [plants, off.slice(0, 5)])

	# 石灯只在入夜后亮
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	atmo.set_dusk(true, true)
	await tree.process_frame
	await tree.process_frame
	var lit := region.lamp_lights[0].light_energy
	atmo.set_dusk(false, true)
	await tree.process_frame
	await tree.process_frame
	check.call(lit > 1.0 and region.lamp_lights[0].light_energy == 0.0, "lamps_follow_dusk", "%.1f" % lit)

	# 5. 走上石阶自动切到下一张；下来时落在牌坊前；走到路口自动出山
	await main_node._push_direction(Vector3(0.0, 0.5, -3.0), Vector2(0.0, -1.0), 90)
	await _settle(tree, router)
	check.call(router.current_region_id == "S05_wudang_mountain", "walk_up_switches_map", router.current_region_id)
	router.travel_to(REGION, "from_mountain", true)
	await tree.physics_frame
	check.call(player.position.distance_to(Vector3(0.0, 0.09, 1.4)) < 0.1, "come_down_in_front_of_gate", str(player.position))
	await main_node._push_direction(Vector3(4.2, 0.0, 16.2), Vector2(0.0, 1.0), 90)
	await _settle(tree, router)
	check.call(router.current_region_id == "T01_watertown_proto", "walk_out_returns_to_cuihu", router.current_region_id)
	check.call(main_node.get_child_count() == children and main_node.atmosphere_system.region_world_materials.is_empty(), "no_leak_after_round_trip", "%d -> %d" % [children, main_node.get_child_count()])
	check.call((env.get_node("CuihuWater") as Node3D).visible, "cuihu_water_back")

	if fails.is_empty():
		print("[WUDANG_GATE_VERIFY_PASS] All %d wudang gate checks passed!" % passed[0])
		tree.quit(0)
	else:
		print("[WUDANG_GATE_VERIFY_FAIL] %d failed: %s" % [fails.size(), fails])
		tree.quit(1)


static func _settle(tree: SceneTree, router: WorldRouter) -> void:
	for _i in range(240):
		await tree.process_frame
		if not router.is_transition_busy():
			return


## 冬天下雪时，名字以 prefixes 开头的部件，每个材质都要登记过、积了雪、防雪范围是这张图自己的
static func season_audit(region: Node, atmo: AtmosphereSystem, prefixes: Array, shelter_x: float) -> Dictionary:
	var stale: Array[String] = []
	var checked := 0
	for mi in region.find_children("*", "GeometryInstance3D", true, false):
		var kind := ""
		var n: Node = mi
		while n != region and kind == "":
			for pre: String in prefixes:
				if String(n.name).begins_with(pre):
					kind = String(n.name)
			n = n.get_parent()
		if kind == "":
			continue
		var mats: Array = []
		if mi is MeshInstance3D and (mi as MeshInstance3D).mesh != null:
			for s in range((mi as MeshInstance3D).mesh.get_surface_count()):
				mats.append((mi as MeshInstance3D).get_active_material(s))
		elif mi is MultiMeshInstance3D and mi.material_override == null:
			for s in range((mi as MultiMeshInstance3D).multimesh.mesh.get_surface_count()):
				mats.append((mi as MultiMeshInstance3D).multimesh.mesh.surface_get_material(s))
		for m: Variant in mats:
			if not m is ShaderMaterial:
				continue
			checked += 1
			var smin: Variant = (m as ShaderMaterial).get_shader_parameter("shelter_min")
			var snow: Variant = (m as ShaderMaterial).get_shader_parameter("snow_amount")
			if not atmo.region_world_materials.has(m) or snow == null or float(snow) < 0.1 or not smin is Vector3 or absf((smin as Vector3).x - shelter_x) > 100.0 and shelter_x > 100.0 or shelter_x < 100.0 and absf((smin as Vector3).x - shelter_x) > 0.05:
				stale.append("%s:%s" % [kind, (m as ShaderMaterial).resource_name])
	return {"checked": checked, "stale": stale}
