class_name WudangGateVerify
extends RefCounted

## 看板 #52 无头门禁：--verify-wudang-gate
## 武当山的山门一块：从翠湖进来、脚下高度、碰撞、跟随镜头不被挡、牌坊横梁变淡、走到路口出山、不漏节点。坐标都是本块坐标，加 AT 才是整张图。

const REGION := "S05_wudang_mountain"
const AT := RegionWudangGate.AT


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

	# 1. 翠湖渡口 [E] 上船，到山门
	main_node.dialogue_quest_manager.run_action("mark_world_sects") # 问过清风使才有这条路
	player.set_pose(NewbieVillage.DOCK, 1, 0)
	await tree.physics_frame
	check.call(main_node.dialogue_quest_manager.try_interact_nearby(true) and router.current_region_id == REGION, "enter_from_cuihu", router.current_region_id)
	var whole := router.active_region_node as RegionWudangMountain
	var region := whole.parts[1] as RegionWudangGate if whole != null else null
	check.call(region != null and region.find_child("WG_Paifang", true, false) != null and region.find_child("WG_Shelter", true, false) != null, "landmarks_built")
	check.call(not (env.get_node("CuihuWater") as Node3D).visible, "no_water_around_gate")
	for _i in range(10):
		await tree.physics_frame
	check.call(router.current_region_id == REGION and not router.is_transition_busy(), "arrival_does_not_bounce_back")

	# 首次进图：石头、牌坊、院墙、草都登记过，换季积雪和风都跟得上；防雪范围是大殿的
	var atmo0: AtmosphereSystem = main_node.atmosphere_system
	check.call(atmo0.get_season_name() == "SPRING" and atmo0.get_weather_name() == "CLEAR", "default_spring_clear")
	atmo0.set_atmosphere_from_names("WINTER", "PRECIP", false, true)
	await tree.process_frame
	await tree.process_frame
	var au := season_audit(region, atmo0, ["WG_Rock", "Kit_", "WG_Paifang", "WG_Wall", "WG_Lamp", "WG_Shelter"], RegionWudangMountain.SHELTER_MIN.x)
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
	while z > -15.9:
		z -= 0.1
		var y := RegionWudangGate.sample_walkable_height(Vector2(0.0, z))
		worst = maxf(worst, absf(y - prev))
		prev = y
	check.call(worst < 0.2 and prev > 4.6, "walk_height_continuous", "max step %.3f, top %.2f" % [worst, prev])

	# 3. 碰撞：院墙、牌坊两侧间、草地边界、守门弟子都挡得住
	for c: Array in [
		["wall_west", Vector3(-11.0, 0.0, 1.6), Vector2(0.0, -1.0), "z", 0.1],
		["side_bay", Vector3(3.55, 0.06, 2.2), Vector2(0.0, -1.0), "z", -0.2],
		["guard", Vector3(-3.3, 0.06, 2.6), Vector2(0.0, -1.0), "z", 1.1],
		["edge_east", Vector3(16.2, 0.0, 6.0), Vector2(1.0, 0.0), "-x", 17.3],
		["edge_south", Vector3(-6.0, 0.0, 18.2), Vector2(0.0, 1.0), "-z", 19.3],
	]:
		var e: Vector3 = await main_node._push_direction(c[1] + AT, c[2], 60) - AT
		var ok: bool = e.z >= c[4] if c[3] == "z" else (e.x <= c[4] if c[3] == "-x" else e.z <= c[4])
		check.call(ok and e.y > -0.5, "blocked_" + String(c[0]), str(e))
	check.call(router.current_region_id == REGION, "still_in_gate_region")

	# 4. 默认跟随镜头：能走的地方都看得见侠客
	freeze(whole, true)
	var solid := solids(whole)
	var hidden: Array[String] = []
	var spots := 0
	for gx in range(-16, 17, 2):
		for gz in range(-14, 19, 2):
			var px := float(gx) if gz >= 0 else float(gx) * 0.12
			var gy := RegionWudangGate.sample_walkable_height(Vector2(px, gz))
			# z = 0 只有门洞能站人
			if gy < -900.0 or (gz == 0 and absf(px) > 1.9):
				continue
			spots += 1
			var hero := AT + Vector3(px, gy, gz)
			var cam: Vector3 = main_node.follow_pose_at(0, hero)["pos"]
			whole.sync_camera_occlusion(cam, hero)
			var by := hidden_by(cam, hero, solid)
			if by != "":
				hidden.append("%.1f,%d:%s" % [px, gz, by])
	check.call(spots > 100 and hidden.size() <= 3, "hero_visible_everywhere", "spots=%d hidden=%s" % [spots, hidden])
	# 过了牌坊往上走，横梁要压到人了：变淡但不消失，退回门前又变回来（镜头低，刚过门时人在门洞里，不用淡）
	var gate := region.find_child("WG_Paifang", true, false) as Node3D
	var past := AT + Vector3(0.0, RegionWudangGate.stair_y(-7.0), -7.0)
	whole.sync_camera_occlusion(main_node.follow_pose_at(0, past)["pos"], past)
	var plaque := region.find_child("SceneSign_sign_wudang_gate", true, false) as Node3D
	var both_shown := gate.visible and plaque.visible
	var faded := region.get_occluder_fader().get_fade("WG_Paifang")
	var under := AT + Vector3(0.0, RegionWudangGate.stair_y(-5.5), -5.5)
	whole.sync_camera_occlusion(main_node.follow_pose_at(0, under)["pos"], under)
	check.call(region.get_occluder_fader().get_fade("WG_Paifang") == 1.0, "paifang_stays_while_hero_shows_through_it")
	var front := AT + Vector3(0.0, 0.09, 3.0)
	whole.sync_camera_occlusion(main_node.follow_pose_at(0, front)["pos"], front)
	check.call(both_shown and is_equal_approx(faded, 0.35) and region.get_occluder_fader().get_fade("WG_Paifang") == 1.0, "paifang_thins_after_passing", "%.2f" % faded)
	# 整张图和各分块的淡出名单不能有同一个节点，不然两边抢着改透明度
	var seen := {}
	var twice: Array[String] = []
	for holder: Node in [whole as Node] + whole.parts:
		for e: Dictionary in holder.get("_entries"):
			if seen.has(e["node"]):
				twice.append(str(e["id"]))
			seen[e["node"]] = true
	var mats: Array = main_node.atmosphere_system.region_world_materials
	var uniq := {}
	for m: Variant in mats:
		uniq[m] = true
	check.call(seen.size() > 30 and twice.is_empty() and uniq.size() == mats.size(), "parts_do_not_overlap", "%d occluders twice=%s, %d mats" % [seen.size(), twice, mats.size()])
	freeze(whole, false)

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

	# 5. 走上石阶一直到半山平台，不切图；走到路口自动出山
	var up: Vector3 = await main_node._push_direction(AT + Vector3(0.0, 0.5, -3.0), Vector2(0.0, -1.0), 420)
	check.call(router.current_region_id == REGION and up.z < 25.0 and absf(up.y - RegionWudangLinks.LAND_Y) < 0.05, "stairs_lead_to_landing", str(up))
	await main_node._push_direction(AT + Vector3(4.2, 0.0, 16.2), Vector2(0.0, 1.0), 90)
	await _settle(tree, router)
	check.call(router.current_region_id == "W00_world_map", "walk_out_to_the_world_map", router.current_region_id)
	router.travel_to("T01_watertown_proto", "from_wudang", true)
	await _settle(tree, router)
	check.call(main_node.get_child_count() == children and main_node.atmosphere_system.region_world_materials == main_node.village_mats["world_materials"], "no_leak_after_round_trip", "%d -> %d" % [children, main_node.get_child_count()])
	check.call((env.get_node("CuihuWater") as Node3D).visible, "cuihu_water_back")

	if fails.is_empty():
		print("[WUDANG_GATE_VERIFY_PASS] All %d wudang gate checks passed!" % passed[0])
		tree.quit(0)
	else:
		print("[WUDANG_GATE_VERIFY_FAIL] %d failed: %s" % [fails.size(), fails])
		tree.quit(1)


## 停掉整张图每帧的淡入淡出，手动对每个站位算遮挡
static func freeze(whole: RegionWudangMountain, on: bool) -> void:
	if not on:
		whole.restore_occluders()
	whole.set_process(not on)
	for part in whole.parts:
		part.set_process(not on)


## 整张图里会挡视线的实体
static func solids(whole: Node3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for mi in whole.find_children("*", "MeshInstance3D", true, false):
		var skip := false
		for pre: String in ["Ground", "GateGround", "KitWedge", "Mist", "WG_Mist", "WG_Guard", "WB_Disciple", "WT_Drill", "@MeshInstance3D"]:
			skip = skip or String(mi.name).begins_with(pre)
		var se := {} if skip else OccluderFader.build_entry(mi.name, mi as Node3D)
		if not se.is_empty():
			out.append(se)
	return out


## 镜头到侠客上半身之间被谁挡住；已经变淡的不算
static func hidden_by(cam: Vector3, hero: Vector3, solid: Array[Dictionary]) -> String:
	var v := hero + Vector3(0.0, 1.0, 0.0) - cam
	for se: Dictionary in solid:
		var n := se["node"] as GeometryInstance3D
		if n.is_visible_in_tree() and n.transparency < 0.4 and OccluderFader.ray_hits_entry(cam, v.normalized(), v.length(), se):
			return str(se["id"])
	return ""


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
