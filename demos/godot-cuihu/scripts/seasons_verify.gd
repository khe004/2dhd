class_name SeasonsVerify
extends RefCounted
## --verify-seasons：全江湖同一个季节；头上有瓦、有棚的地方不落雪、雨和叶子（看板 #124）

const OUTDOOR := {
	"T01_watertown_proto": "default", "T02_heifeng_road_proto": "from_east", "C01_luoyang_city": "plaza", "C01_ly_south_gate": "from_road", "W00_world_map": "from_luoyang",
	"C01_ly_wuguan_yard": "from_city", "S05_wudang_mountain": "from_road", "S05_wudang_wild": "from_yard",
}


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[SEASONS_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[SEASONS_FAIL] %s %s" % [label, detail])
	var gs: GameStateStore = main_node.get("game_state")
	var router: WorldRouter = main_node.get("world_router")
	var atmo: AtmosphereSystem = main_node.get("atmosphere_system")
	var bm: BattleManager = main_node.get("battle_manager")
	var player: PlayerController = main_node.get("player")
	NewbieVerify._bind(main_node)
	gs.reset_to_new_game()

	# ---------- 1. 同一天走遍各处，哪儿都是同一个季节；没拜师也一样
	var listed: Array = router.regions_by_id.keys().filter(func(id: String) -> bool:
		return str(router.regions_by_id[id].get("region_type", "")) != "interior_room" and not bool(router.regions_by_id[id].get("enclosed", false)))
	var missing := listed.filter(func(id: String) -> bool: return not OUTDOOR.has(id) and not id.begins_with("C01_ly_") and not id in WorldRouter.WUDANG_ROOMS and id != "S01_shaolin_mountain") # 少林还没开
	check.call(missing.is_empty(), "every_outdoor_map_is_checked", str(missing))
	for q in range(4):
		gs.world_calendar["season_index"] = q
		gs.world_calendar["day"] = GameStateStore.DAYS_PER_MONTH * 2 + 1
		var want: String = SectStoryDirector.SEASON_IDS[GameStateStore.season_of(gs.world_calendar)]
		var odd: Array[String] = []
		for id: String in OUTDOOR:
			router.travel_to(id, OUTDOOR[id], true)
			if atmo.get_season_name() != want:
				odd.append("%s=%s" % [id, atmo.get_season_name()])
		check.call(odd.is_empty(), "one_season_everywhere_%d" % q, str(odd))
	# 站在图里过日子，当场换季
	for id: String in ["T01_watertown_proto", "T02_heifeng_road_proto"]:
		gs.world_calendar["season_index"] = 1
		gs.world_calendar["day"] = GameStateStore.DAYS_PER_MONTH * 2 + 1
		router.travel_to(id, OUTDOOR[id], true)
		var before := atmo.current_season
		gs.advance_day(GameStateStore.DAYS_PER_SEASON)
		await NewbieVerify._settle(tree)
		check.call(before == AtmosphereSystem.Season.SUMMER and atmo.current_season == AtmosphereSystem.Season.AUTUMN, "season_turns_on_the_spot_" + id, "%d %d" % [before, atmo.current_season])

	# ---------- 2. 战斗里还是外面的天
	gs.world_calendar["season_index"] = 3
	gs.world_calendar["day"] = GameStateStore.DAYS_PER_MONTH * 2 + 1
	router.travel_to("T02_heifeng_road_proto", "from_east", true)
	var sun := atmo.sun_light.light_color
	NewbieVerify._enter(BattleManager.ENCOUNTER_BANDITS)
	check.call(atmo.current_season == AtmosphereSystem.Season.WINTER and atmo.in_battle_mode and atmo.sun_light.light_color.is_equal_approx(sun), "battle_keeps_the_weather_outside")
	check.call(atmo.particle_root.position == Vector3.ZERO and atmo.live_roofs == atmo.battle_roofs, "battle_uses_its_own_roofs")
	NewbieVerify._leave()
	check.call(atmo.particle_root.position.distance_to(player.position) < 1.0 and atmo.live_roofs == atmo.region_roofs, "roofs_and_snow_come_back_after_the_battle")
	# 屋里开打，棋盘在屋外：外面下雪就是下雪，打完屋里还是原来的光
	router.travel_to("S05_wudang_hall", "", true)
	var room := atmo.current_season
	NewbieVerify._enter(BattleManager.ENCOUNTER_BANDITS)
	var outside := atmo.current_season
	NewbieVerify._leave()
	check.call(room != AtmosphereSystem.Season.WINTER and outside == AtmosphereSystem.Season.WINTER and atmo.current_season == room, "fight_from_a_room_is_out_in_the_snow", "%d %d %d" % [room, outside, atmo.current_season])

	# ---------- 3. 洛阳：每家铺子、每个摊棚底下都干着，街上和瓦面照样积雪
	router.travel_to("C01_luoyang_city", "plaza", true)
	var roofs := atmo.region_roofs
	var leaks: Array[String] = []
	var n := 0
	for block: GDScript in [RegionLuoyangCity, RegionLuoyangEastMarket, RegionLuoyangNorthStreet, RegionLuoyangWestWard]:
		var consts := block.get_script_constant_map()
		var at: Vector3 = consts["AT"] if block != RegionLuoyangCity else Vector3.ZERO
		for s: Array in consts["SHOPS"]:
			if s[0] == "LYW_Yard": # 院门，进门就是露天
				continue
			for dx: float in [-0.6, 0.0, 0.6]: # 敞着门往里一步，左中右
				var p := at + Vector3(float(s[1]) + dx * float(s[6]), float(s[3]) + 0.05, float(s[2]) - 0.8)
				n += 1
				if not roofs.covers(p):
					leaks.append("%s %s" % [s[0], p])
		for s: Array in consts.get("STALLS", []):
			n += 1
			if not roofs.covers(at + Vector3(float(s[1]), 0.8, float(s[5]))):
				leaks.append(str(s[0]))
	check.call(leaks.is_empty() and n > 30, "shops_and_stalls_stay_dry", "%d 处 %s" % [n, leaks])
	var tea := Vector3(49.3, 0.65, -9.5)
	check.call(roofs.covers(tea) and roofs.covers(tea + Vector3(0.0, 2.0, 0.0)) and not roofs.covers(Vector3(49.3, 0.0, -1.8)) and not roofs.covers(tea + Vector3(0.0, 30.0, 0.0)), "teahouse_dry_street_open")
	var open := 0
	for i in range(roofs.data.size()): # 屋面自己要能积雪
		if roofs.data[i] > RoofMap.OPEN and not roofs.covers(Vector3(roofs.rect.position.x + (i % roofs.w + 0.5) * RoofMap.CELL, roofs.data[i] - 0.05, roofs.rect.position.y + (i / roofs.w + 0.5) * RoofMap.CELL)):
			open += 1
	check.call(open > 10000, "roof_tiles_still_catch_snow", str(open))
	var roads := 0
	for m in atmo.region_world_materials:
		if m.resource_name.contains("lys_road") and float(m.get_shader_parameter("snow_swept")) > 0.0:
			roads += 1
	check.call(roads == 2 and atmo.region_snow_floor < RegionLuoyangEastMarket.QUAY, "streets_get_snow_down_to_the_quay", "%d %.2f" % [roads, atmo.region_snow_floor])

	# ---------- 4. 别处的屋檐；室外空地不能误判
	router.travel_to("T01_watertown_proto", "default", true)
	check.call(atmo.region_roofs.covers(Vector3(4.2, 1.45, -1.6)) and not atmo.region_roofs.covers(player.position + Vector3(0.0, 0.0, 3.0)), "cuihu_teahouse_dry")
	check.call(atmo.particle_root.position.distance_to(player.position) < 1.0, "weather_arrives_with_the_hero", str(atmo.particle_root.position))
	var land := main_node.get("village_land") as Node3D
	var wet: Array[String] = []
	for s: Array in [["CV_Desk", Vector3(0.0, 0.05, 0.0)], ["CV_Stable", Vector3(0.0, 0.05, 0.9)], ["CV_House_2", Vector3(2.8, 0.05, 0.4)], ["CV_House_3", Vector3(2.6, 0.05, 0.4)]]:
		var part := land.find_child(s[0], true, false) as Node3D
		if not atmo.region_roofs.covers(part.global_transform * (s[1] as Vector3)):
			wet.append(s[0])
	var rack := land.find_child("CV_NetRack*", true, false) as Node3D
	var jetty := land.find_child("CV_Jetty", true, false) as Node3D
	check.call(wet.is_empty() and rack != null and not atmo.region_roofs.covers(rack.global_transform * Vector3(-0.86, 0.02, 0.06)) and not atmo.region_roofs.covers(jetty.global_transform * Vector3(0.0, 0.02, 0.0)), "cuihu_sheds_dry_nets_and_jetty_open", str(wet))
	router.travel_to("S05_wudang_mountain", "from_taiji_plaza", true)
	check.call(atmo.region_roofs.covers(Vector3(2.8, 2.35, -13.4)) and not atmo.region_roofs.covers(Vector3(0.0, 0.05, 4.2)), "wudang_porch_dry_plaza_open")

	# ---------- 秋叶：洛阳自己那份也认屋檐；武馆院子是露天的，用公共那份
	gs.world_calendar["season_index"] = 2
	gs.world_calendar["day"] = GameStateStore.DAYS_PER_MONTH * 2 + 1
	router.travel_to("C01_luoyang_city", "plaza", true)
	var own := (router.active_region_node as RegionLuoyangCity).ambient.get_leaf_emitter()
	var in_city := atmo.autumn_maple_leaves.emitting
	var leaf_mat := (own.mesh as QuadMesh).material as ShaderMaterial
	router.travel_to("C01_ly_wuguan_yard", "from_city", true)
	check.call(not in_city and leaf_mat != null and leaf_mat.shader.resource_path.ends_with("weather_particle.gdshader") and atmo.autumn_maple_leaves.emitting, "autumn_leaves_everywhere_but_under_roofs")
	router.travel_to("S05_wudang_mountain", "from_taiji_plaza", true)

	# 冬天从客栈出来：屋里那份固定的秋光不能把叶子带到街上
	gs.world_calendar["season_index"] = 3
	router.travel_to("C01_ly_inn_hall", "from_city", true)
	await tree.process_frame
	router.travel_to("C01_luoyang_city", "plaza", true)
	var shown := func() -> Array: # 眼前看得见的那几样，停着的不能留在画面上
		return [atmo.rain_particles, atmo.snow_particles, atmo.spring_petals, atmo.spring_catkins, atmo.autumn_maple_leaves].filter(func(e: Node3D) -> bool: return e.visible)
	check.call(shown.call() == [atmo.snow_particles] and atmo.snow_particles.emitting and atmo.particle_root.position.distance_to(player.position) < 1.0, "no_autumn_leaves_out_of_the_inn", str(shown.call()))
	router.travel_to("S05_wudang_mountain", "from_taiji_plaza", true)
	var winter: Array = shown.call()
	gs.world_calendar["season_index"] = 2 # 站着没动，入秋了：藏起来的叶子要能再亮出来
	router.refresh_atmosphere()
	check.call(winter == [atmo.snow_particles] and shown.call() == [atmo.autumn_maple_leaves] and atmo.autumn_maple_leaves.emitting, "hidden_leaves_come_back_in_autumn", str(shown.call()))

	# ---------- 5. 雨雪花叶跟着人走，三种着色器都认屋檐
	player.set_pose(Vector3(0.0, -6.7, 49.0), 3, 0)
	await tree.process_frame
	check.call(atmo.particle_root.position.distance_to(player.position) < 1.0, "weather_follows_the_hero", str(atmo.particle_root.position))
	for f: String in ["world_season_pbr", "ground_blend", "weather_particle"]:
		check.call(FileAccess.get_file_as_string("res://shaders/%s.gdshader" % f).contains("under_roof("), "shader_reads_the_roofs_" + f)
	check.call(bm != null and not atmo.in_battle_mode, "left_the_battle")

	if fails.is_empty():
		print("[SEASONS_VERIFY_PASS] All %d seasons checks passed!" % passed[0])
	else:
		print("[SEASONS_VERIFY_FAIL] %d failed: %s" % [fails.size(), ", ".join(fails)])
	tree.quit(0 if fails.is_empty() else 1)
