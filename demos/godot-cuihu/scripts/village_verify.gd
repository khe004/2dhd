class_name VillageVerify
extends RefCounted

## 看板 #102 无头门禁：--verify-village
## 翠湖新手村：主路从渡口走到西村口、北坡绕一圈都走得通，水边走不下去，镜头看得见人，草木落地，换季，离开时整村藏干净。

const HOME := "T01_watertown_proto"
## 主路：渡口 → 渔家 → 茶楼前沿 → 石拱桥 → 车马场 → 西村口
const MAIN := [Vector2(26.0, 8.0), Vector2(26.0, 3.2), Vector2(18.0, 2.8), Vector2(12.0, 2.2), Vector2(8.6, 1.3), Vector2(6.6, 1.2), Vector2(5.0, 1.95), Vector2(3.4, 1.95), Vector2(2.7, 1.4), Vector2(0.5, 1.5), Vector2(-3.2, 1.6), Vector2(-6.4, 1.6), Vector2(-11.0, 3.0), Vector2(-18.0, 2.6), Vector2(-25.0, 3.4), Vector2(-31.0, 1.0), Vector2(-38.0, 2.2), Vector2(-41.0, 1.8), Vector2(-42.8, 0.6), Vector2(-43.0, -1.2), Vector2(-43.0, -2.4)]
## 北坡：渔家西头 → 独木桥 → 土地庙 → 车马场 → 听水石
const LOOP := [Vector2(12.6, -2.5), Vector2(11.0, -7.5), Vector2(8.0, -11.0), Vector2(3.0, -14.6), Vector2(-1.0, -16.0), Vector2(-3.6, -16.4), Vector2(-7.0, -16.1), Vector2(-10.0, -15.6), Vector2(-16.4, -13.8), Vector2(-21.0, -8.5), Vector2(-20.0, -2.0), Vector2(-18.0, 2.6), Vector2(-8.8, 2.4), Vector2(-9.6, -0.6), Vector2(-8.7, -5.6)]


static func _at(x: float, z: float) -> Vector3:
	return Vector3(x, PlayerController.sample_walkable_height(Vector2(x, z)), z)


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[VILLAGE_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[VILLAGE_FAIL] %s %s" % [label, detail])
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	var save: SaveManager = main_node.save_manager
	var land: VillageLand = main_node.village_land

	var missing: Array[String] = []
	for ln in ["CV_Jetty", "CV_Ferry", "CV_Gangplank", "CV_Desk", "CV_House_0", "CV_House_1", "CV_House_2", "CV_House_3", "CV_Stable", "CV_Cart", "CV_Shrine", "CV_Pavilion", "CV_Gate", "CV_ListenStone", "WW_LogBridge", "WaterfallRibbon", "SceneSign_sign_cuihudu", "SceneSign_sign_tingshui"]:
		if land.find_child(ln, true, false) == null:
			missing.append(ln)
	check.call(missing.is_empty(), "landmarks_built", str(missing))

	# 像素密度、点采样
	var density := PixelDensityAudit.collect(land)
	var coarse: Array[String] = []
	for k: Variant in density.keys():
		var ratio := float((density[k] as Dictionary)["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			coarse.append("%s %.2fx" % [k, ratio])
	var linear: int = main_node._count_linear_filtered_world_mats(land)
	check.call(density.size() >= 8 and coarse.is_empty() and linear == 0, "pixel_density_and_nearest", "mats=%d off=%s linear=%d" % [density.size(), coarse, linear])

	# 换季
	main_node.game_state.world_calendar["season_index"] = 3 # 翠湖跟着日历走，日子也要拨到冬天
	main_node.game_state.world_calendar["day"] = GameStateStore.DAYS_PER_MONTH * 2 + 1
	atmo.set_atmosphere_from_names("WINTER", "PRECIP", false, true)
	await tree.process_frame
	await tree.process_frame
	var au := WudangGateVerify.season_audit(land, atmo, ["CV_", "WW_", "Kit_"], 999.0)
	check.call(int(au["checked"]) > 40 and (au["stale"] as Array).is_empty(), "all_stone_and_wood_follow_season", "%d surfaces, stale=%s" % [au["checked"], (au["stale"] as Array).slice(0, 8)])
	atmo.set_atmosphere_from_names("SUMMER", "CLEAR", false, true)

	# 主路和北坡真走一遍（路口离官道的触发圈还差一步，不会切图）
	player.set_pose(_at(26.0, 10.8), 3, 0)
	var walked: Array = await WudangWildVerify._walk(main_node, MAIN)
	check.call(walked[0] == null and router.current_region_id == HOME, "walk_dock_to_west_gate", "stuck=%s at %s" % [walked[0], player.position])
	check.call(float(walked[1]) < 0.12, "main_road_has_no_jumps", "max step %.3f" % walked[1])
	player.set_pose(_at(12.0, 2.2), 3, 0)
	walked = await WudangWildVerify._walk(main_node, LOOP)
	check.call(walked[0] == null, "walk_hill_loop_to_listening_stone", "stuck=%s at %s" % [walked[0], player.position])
	check.call(float(walked[1]) < 0.16, "hill_loop_has_no_jumps", "max step %.3f" % walked[1])

	# 水边、崖边、村外都走不下去
	for e: Array in [["shrine_cliff", _at(-14.6, -15.2), Vector2(0.0, -1.0)], ["log_cliff", _at(-9.0, -15.9), Vector2(0.0, -1.0)], ["jetty_end", _at(26.0, 11.0), Vector2(0.0, 1.0)], ["jetty_side", _at(26.0, 7.0), Vector2(1.0, 0.0)], ["ferry_shore", _at(22.0, 3.6), Vector2(0.0, 1.0)], ["yard_shore", _at(-16.0, 4.6), Vector2(0.0, 1.0)], ["pool", _at(-8.0, -6.1), Vector2(1.0, 0.0)], ["log_bridge_side", _at(-3.65, -16.4), Vector2(0.0, 1.0)], ["zhou_house", _at(-25.0, 0.4), Vector2(0.0, -1.0)], ["jetty_crate", _at(27.6, 10.5), Vector2(1.0, 0.0)], ["west_road_end", _at(-43.0, -4.2), Vector2(0.0, -1.0)]]:
		var end: Vector3 = await main_node._push_direction(e[1], e[2], 70)
		var q := Vector2(end.x, end.z)
		check.call(PlayerController.sample_walkable_height(q) > -900.0 and end.distance_to(e[1]) < (0.9 if e[0] == "jetty_crate" else 3.4), "blocked_" + String(e[0]), str(end))

	# 树和芦苇照在水里，矮草小花不进倒影
	var bad_layer: Array[String] = []
	for m in land.find_children("*", "MultiMeshInstance3D", true, false):
		var id := String(m.name)
		if not id.begins_with("Bed_"):
			continue
		var far_wood := String(m.get_parent().name).begins_with("Wood") and int(String(m.get_parent().name).get_slice("_", 2)) - 9 <= -2 # 坡顶后面的林子
		var low := far_wood or (id.contains("fern") or id.contains("flower") or id.contains("grass")) and not id.contains("reed")
		if ((m as VisualInstance3D).layers == WaterSystem.LAYER_MAIN_ONLY) != low:
			bad_layer.append(id)
	check.call(bad_layer.is_empty(), "only_low_plants_skip_reflection", str(bad_layer.slice(0, 5)))

	# 出生点站得住
	for sp: Dictionary in router.get_region_data(HOME)["spawns"].values():
		var a: Array = sp["pos"]
		check.call(save.can_stand_at(Vector3(a[0], a[1], a[2])), "spawn_is_free", str(a))
	check.call(not save.can_stand_at(on(VillageLand.CART)), "cart_is_solid")

	# 镜头：能走的地方都看得见人
	land.set_process(false)
	var solid := WudangGateVerify.solids(land)
	var spots: Array[Vector3] = []
	var hidden: Array[String] = []
	for gx in range(-46, 36):
		for gz in range(-20, 13):
			var hero := Vector3(gx, VillageGround.walk_height(Vector2(gx, gz)), gz)
			if hero.y < -900.0 or not save.can_stand_at(hero):
				continue
			spots.append(hero)
			var cam: Vector3 = main_node.follow_pose_at(0, hero)["pos"]
			land.sync_camera_occlusion(cam, hero)
			var by := WudangGateVerify.hidden_by(cam, hero, solid)
			if by != "":
				hidden.append("%d,%d:%s" % [gx, gz, by])
	check.call(spots.size() > 330 and hidden.size() <= 3, "hero_visible_everywhere", "spots=%d hidden=%s" % [spots.size(), hidden.slice(0, 12)])
	land.get_occluder_fader().restore_all()
	land.set_process(true)

	# 草木够密、落地、不长在路上
	var count := {"Wood": 0, "Bed": 0}
	var off: Array[String] = []
	var in_way: Array[String] = []
	for n in land.get_node("VillagePlants").find_children("Bed_*", "MultiMeshInstance3D", true, false):
		var kind := "Wood" if String(n.get_parent().name).begins_with("Wood") else "Bed"
		for r: Vector3 in n.get_meta(PlantBeds.ROOTS_META):
			count[kind] += 1
			var p := Vector2(r.x, r.z)
			if VillageGround.off_walk(p) < 0.3 or (VillageGround.shore(p) > 0.3 and r.y - VillageGround.height(p) > 0.1):
				off.append(str(r))
			if kind == "Wood":
				for h in spots:
					if r.z - h.z > 0.0 and r.z - h.z < 17.0 and absf(r.x - h.x) < 1.2:
						in_way.append("%s>%s" % [r, h])
						break
	check.call(count["Wood"] > 300 and in_way.is_empty(), "forest_dense_and_clear_of_camera", "%d, in way=%s" % [count["Wood"], in_way.slice(0, 4)])
	check.call(count["Bed"] > 1500 and off.is_empty(), "undergrowth_dense_and_grounded", "%d, off=%s" % [count["Bed"], off.slice(0, 5)])

	# 入夜有灯
	land.set_dusk(true)
	var lit := land.lamp_lights.filter(func(l: OmniLight3D) -> bool: return l.light_energy > 1.0).size()
	land.set_dusk(false)
	check.call(lit >= VillageLand.MOONLIT.size() + 6 and land.lamp_lights.all(func(l: OmniLight3D) -> bool: return l.light_energy <= 0.0), "lamps_and_moonlight_only_at_night", "%d lit" % lit)

	# 打完一仗回来，共用的湖底和远山不能压到新村子上
	main_node.call("_enter_battle_immediate", false)
	main_node.call("_exit_battle_immediate")
	check.call(land.visible and ["PondBed", "DistantInkMountains"].all(func(n: String) -> bool: return not (main_node.get_node("Environment").get_node(n) as Node3D).visible), "old_backdrop_stays_away_after_battle")

	# 去官道：整村藏起来，碰撞跟着关，共用的湖面换回小的；回来都恢复
	var env := main_node.get_node("Environment")
	var water := (env.get_node("CuihuWater") as MeshInstance3D).mesh as PlaneMesh
	check.call(land.visible and water.size == VillageLand.LAKE.size and not (env.get_node("PondBed") as Node3D).visible, "wide_lake_at_home", str(water.size))
	router.travel_to("T02_heifeng_road_proto", "from_east", true)
	await tree.physics_frame
	var left: Array[String] = []
	for b in land.find_children("*", "StaticBody3D", true, false):
		if (b as StaticBody3D).collision_layer != 0:
			left.append(String(b.get_parent().name))
	check.call(not land.visible and left.is_empty() and water.size == Vector2(52.0, 40.0) and (env.get_node("PondBed") as Node3D).visible, "village_hides_clean", "%s %s" % [left, water.size])
	router.travel_to(HOME, "from_west_road", true)
	await tree.physics_frame
	check.call(land.visible and land.collision_root.collision_layer == CollisionBuilder.LAYER_LOWER and water.size == VillageLand.LAKE.size and atmo.region_world_materials == main_node.village_mats["world_materials"], "village_comes_back")

	if fails.is_empty():
		print("[VILLAGE_VERIFY_PASS] All %d village checks passed!" % passed[0])
		tree.quit(0)
	else:
		print("[VILLAGE_VERIFY_FAIL] %d failed: %s" % [fails.size(), fails])
		tree.quit(1)


static func on(p: Vector2) -> Vector3:
	return Vector3(p.x, VillageGround.height(p), p.y)
