class_name WorldMapVerify
extends RefCounted

## 江湖大地图门禁（看板 #67）：洛阳、黑风官道、翠湖、武当四处走得通，渡船能坐、出了小图站回原处；走够路过一天；山贼看得见、躲得开、
## 碰上就打、打赢几天不来；M 页认得地方，点一下自己走过去；路上没有树挡人；小模型的像素不比人细。

const MAP := "W00_world_map"
const GATE := "C01_ly_south_gate"
const PASS := "T02_heifeng_road_proto"
const CUIHU := "T01_watertown_proto"
const WUDANG := "S05_wudang_mountain"
const ROADBLOCK := "enc_bandit_heifeng_squad"


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[WORLD_MAP_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[WORLD_MAP_FAIL] %s %s" % [label, detail])
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	var gs: GameStateStore = main_node.game_state
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager
	var pages: MenuPages = main_node.menu_pages

	# ---------- 1. 两头进出：小图的大门通到大路，大路上的城门、山口通回小图
	router.travel_to(PASS, "from_west", true)
	await _settle(tree)
	player.set_pose(Vector3(-15.6, 0.65, 1.5), 1, 0)
	dq.try_interact_nearby(true)
	await _arrive(tree, router)
	check.call(router.current_region_id == MAP and _hero(player).distance_to(Vector2(221.6, 112.9)) < 0.5, "pass_leads_to_the_road", "%s %s" % [router.current_region_id, player.position])
	var map := router.active_region_node as RegionWorldMap
	check.call(is_equal_approx(player.position.y, WorldMapLand.height(_hero(player))), "feet_on_the_ground")

	# ---------- 2. 在图上点洛阳，自己走过去；一路没卡住，日子跟着过
	router.encounters_off = true # 这一趟先不管山贼
	map.folk.refresh_bands()
	var day0 := EscortFate.day_of(gs.world_calendar)
	gs.set_flag(WorldMapTrip.WALKED, 0.0, false)
	router.visited_regions.erase(GATE)
	router.visited_regions.erase("C01_luoyang_city")
	pages.open("map")
	pages.map_page.pick("luoyang")
	var refused := map.trip.goal == "" and pages.is_open and pages.map_page.note.text.contains("还没去过")
	router.visited_regions[GATE] = true
	pages.map_page.pick("xiangyang")
	var far := map.trip.goal == "" and pages.map_page.note.text.contains("还没去过")
	pages.map_page.pick("shaolin")
	var cloudy := map.trip.goal == "" and pages.map_page.note.text.contains("云雾")
	var promised := map.trip.days_to("luoyang")
	pages.map_page.pick("luoyang")
	check.call(refused and far and cloudy and not pages.is_open and map.trip.goal == "luoyang", "click_only_goes_where_you_have_been", str([refused, far, cloudy, map.trip.goal]))
	var length := 0.0
	for i in range(1, map.trip.path.size()):
		length += map.trip.path[i].distance_to(map.trip.path[i - 1])
	var hidden: Array[String] = []
	var lowest := 0.0
	for _i in range(60 * 40):
		if router.current_region_id != MAP or router._transition_busy:
			break
		await tree.physics_frame
		lowest = maxf(lowest, absf(player.position.y - WorldMapLand.height(_hero(player))))
	var days := EscortFate.day_of(gs.world_calendar) - day0
	await _arrive(tree, router)
	check.call(router.current_region_id == GATE and not player.use_forced_input and not player.controls_locked, "walks_itself_to_the_gate", "%.0f 米 %s" % [length, router.current_region_id])
	check.call(promised >= 1 and days == promised, "walking_takes_days", "图上说 %d 天，走了 %d 天" % [promised, days])
	check.call(lowest < 0.02, "never_floats_or_sinks", "%.3f" % lowest)
	check.call(is_equal_approx(player.sprite_mesh.scale.y, 1.0), "hero_shape_restored_off_the_map")

	# ---------- 3. 从洛阳出来，站在城门外
	player.set_pose(Vector3(3.4, 0.0, 17.2), 0, 0)
	dq.try_interact_nearby(true)
	await _arrive(tree, router)
	map = router.active_region_node as RegionWorldMap
	check.call(router.current_region_id == MAP and _hero(player).distance_to(Vector2(168.0, 93.6)) < 0.5, "city_leads_to_the_road", str(player.position))

	# ---------- 4. 走不进城墙、水里、山里；没开的岔路有话说
	var blocked := 0
	for p: Vector2 in [Vector2(168, 84), Vector2(162, 87), Vector2(168, 70), Vector2(226, 104), Vector2(175, 133), Vector2(300, 137), Vector2(138, 132)]:
		blocked += 0 if WorldMapLand.can_walk(p) else 1
	check.call(blocked == 7, "walls_water_and_cliffs_stop_you", str(blocked))
	var said: Array[String] = []
	var on_blocked := func(_id: String, msg: String) -> void: said.append(msg)
	router.portal_blocked.connect(on_blocked)
	for pd: Dictionary in router.active_portals:
		if not bool(pd["enabled"]):
			var tp: Array = pd["trigger_pos"]
			player.set_pose(Vector3(168.0, 0.0, 95.0), 0, 0)
			await _settle(tree)
			player.set_pose(Vector3(tp[0], tp[1], tp[2]), 0, 0)
			await _settle(tree)
			if not WorldMapLand.can_walk(Vector2(tp[0], tp[2])):
				said.append("走不到 " + str(pd["portal_id"]))
	router.portal_blocked.disconnect(on_blocked)
	check.call(said.size() == 3 and said.all(func(m: String) -> bool: return not m.begins_with("走不到")) and router.current_region_id == MAP, "closed_roads_say_why", str(said))
	dq.clear_toast()

	# ---------- 5. 山贼：看见你就追，跑远了作罢；碰上开打；赢了几天不在，输了放你走
	router.encounters_off = false
	map.folk.refresh_bands()
	var band: Dictionary = map.folk.bands[0]
	var home: Vector2 = band["home"]
	player.set_pose(_at(home + Vector2(-14.0, -3.0)), 2, 0)
	for _i in range(30):
		map.folk.tick(0.1)
	var calm := str(band["state"]) == "patrol"
	player.set_pose(_at(band["pos"] + Vector2(-3.5, 0.0)), 2, 0)
	map.folk.tick(0.05)
	var seen := str(band["state"]) == "chase" and (band["actors"][0] as CutsceneActor).is_emoting() and (band["actors"][0] as CutsceneActor).visible
	var gap := 3.5
	# 主角跑、山贼追：越拉越远
	for _i in range(60):
		gap += (player.run_speed - WorldMapFolk.CHASE_SPEED) * 0.05
	player.set_pose(_at(home + Vector2(-14.0, -3.0)), 1, 0)
	for _i in range(3):
		map.folk.tick(0.05)
	check.call(calm and seen and gap > 7.0 and str(band["state"]) in ["home", "patrol"] and not main_node.in_battle_mode, "bandits_can_be_outrun", str([calm, seen, gap, band["state"]]))
	for b: Dictionary in map.folk.bands:
		var enc := str(b["def"]["encounter"])
		var flag := WorldMapFolk.gone_flag(b["id"])
		check.call(main_node.battle_manager.is_table_encounter(enc) and bool(EnemyAI.get_encounter(enc).get("repeatable", false)), "band_has_a_fight_" + str(b["id"]), enc)
		for won: bool in [false, true]:
			await _unlocked(main_node) # 上一场的墨幕收干净再来
			player.controls_locked = false
			b["pos"] = b["home"]
			b["state"] = "patrol"
			b["grace"] = 0.0
			player.set_pose(_at(b["home"] + Vector2(-0.5, 0.0)), 2, 0)
			map.folk.tick(0.05)
			map.folk.tick(0.05)
			var asked := str(b["state"]) == "fight"
			for _i in range(600):
				if main_node.in_battle_mode:
					break
				await tree.process_frame
			var fought: bool = main_node.in_battle_mode and main_node.active_encounter_id == enc and not map.is_visible_in_tree()
			var d0 := EscortFate.day_of(gs.world_calendar)
			main_node.battle_manager.phase = BattleManager.Phase.VICTORY if won else BattleManager.Phase.DEFEAT
			main_node._exit_battle_immediate()
			player.controls_locked = false
			await _settle(tree)
			var back := router.current_region_id == MAP and map.is_visible_in_tree() and EscortFate.day_of(gs.world_calendar) == d0
			if not won:
				map.folk.tick(0.05)
				check.call(asked and fought and back and str(b["state"]) in ["home", "patrol"] and not map.folk.is_chased(), "losing_lets_you_go_" + str(b["id"]), str([asked, fought, back, b["state"]]))
				continue
			player.set_pose(_at(Vector2(180.0, 96.8)), 2, 0)
			map.folk.tick(0.05)
			var away := str(b["state"]) == "gone" and not (b["actors"][0] as CutsceneActor).visible
			gs.advance_day(int(b["def"]["back_days"]) - 1)
			map.folk.tick(0.05)
			away = away and str(b["state"]) == "gone"
			gs.advance_day(1)
			map.folk.tick(0.05)
			check.call(asked and fought and back and away and str(b["state"]) == "patrol" and gs.has_flag(flag), "winning_clears_the_road_for_days_" + str(b["id"]), str([asked, fought, back, away, b["state"]]))

	# ---------- 5b. 两伙一起扑上来只打一场，另一伙不会僵在原地；仗没打起来也缓得过来
	await _unlocked(main_node)
	player.controls_locked = false
	map.folk.refresh_bands()
	var spot := Vector2(186.0, 97.4)
	player.set_pose(_at(spot), 2, 0)
	for b: Dictionary in map.folk.bands:
		b["pos"] = spot + Vector2(0.4, 0.0)
		b["state"] = "chase"
		b["grace"] = 0.0
	map.folk.tick(0.02)
	var fighting := map.folk.bands.filter(func(b: Dictionary) -> bool: return str(b["state"]) == "fight").size()
	for _i in range(600):
		if main_node.in_battle_mode:
			break
		await tree.process_frame
	main_node.battle_manager.phase = BattleManager.Phase.DEFEAT
	main_node._exit_battle_immediate()
	player.set_pose(_at(Vector2(180.0, 96.8)), 2, 0)
	await _unlocked(main_node)
	player.controls_locked = false
	map.folk.bands[0]["state"] = "fight" # 当作没收到打完的消息
	map.folk.tick(0.02)
	map.folk.tick(0.02)
	check.call(fighting == 1 and not map.folk.is_chased(), "two_bands_make_one_fight", "%d %s" % [fighting, map.folk.bands.map(func(b: Dictionary) -> String: return b["state"])])

	# ---------- 5c. 打跑了再存档，换个新进度再读回来，人还是不在；不足一天的路也接得上
	var sv: SaveManager = main_node.save_manager
	sv.save_dir = "user://saves_verify_world_map"
	sv.autosave_enabled = false
	gs.set_flag(WorldMapFolk.gone_flag("road_bandits"), map.folk.today())
	map.folk.refresh_bands()
	gs.set_flag(WorldMapTrip.WALKED, 7.5, false)
	var stood := player.position
	var saved := sv.save_slot("slot_1")
	gs.global_flags.clear()
	router.travel_to(GATE, "from_road", true)
	await _settle(tree)
	var loaded := sv.load_slot("slot_1", true) == "ok"
	await _settle(tree)
	map = router.active_region_node as RegionWorldMap
	check.call(saved and loaded and map != null and str(map.folk.bands[0]["state"]) == "gone" and player.position.distance_to(stood) < 0.1 and absf(WorldMapTrip.walked_of(gs) - 7.5) < 0.05, "loading_keeps_the_road_clear", str([saved, loaded, map.folk.bands[0]["state"] if map != null else "", WorldMapTrip.walked_of(gs)]))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sv.slot_path("slot_1")))

	# ---------- 5d. 自动赶路随时停得下来；站在城门跟前点，也是当天就到
	router.encounters_off = true
	map.folk.refresh_bands()
	router.visited_regions[GATE] = true
	var went := map.trip.go_to("luoyang")
	for _i in range(20):
		await tree.physics_frame
	var ran := player.use_forced_input
	Input.action_press("move_right")
	for _i in range(3):
		await tree.physics_frame
	Input.action_release("move_right")
	var stopped := map.trip.goal == "" and not player.use_forced_input
	map.trip.go_to("luoyang")
	for _i in range(3):
		await tree.physics_frame
	map.visible = false
	for _i in range(3):
		await tree.physics_frame
	var dropped := map.trip.goal == "" and not player.use_forced_input
	map.visible = true
	check.call(went and ran and stopped and dropped, "auto_walk_lets_go", str([went, ran, stopped, dropped]))
	gs.set_flag(WorldMapTrip.WALKED, 0.0, false)
	player.set_pose(_at(Vector2(168.0, 92.6)), 3, 0)
	check.call(map.trip.days_to("luoyang") == 0, "next_to_the_gate_is_today", str(map.trip.days_to("luoyang")))
	router.encounters_off = false
	map.folk.refresh_bands()
	var was: Dictionary = gs.world_calendar.duplicate(true)
	gs.world_calendar["season_index"] = 1 # 四月三十，再过一天就入夏
	gs.world_calendar["day"] = GameStateStore.DAYS_PER_MONTH
	router.refresh_atmosphere()
	var before: String = main_node.atmosphere_system.get_season_name()
	map.trip.walk(20.0)
	var after: String = main_node.atmosphere_system.get_season_name()
	check.call(before == "SPRING" and after == "SUMMER", "seasons_turn_while_walking", "%s -> %s" % [before, after])
	gs.world_calendar = was
	router.refresh_atmosphere()
	check.call(CuihuHUD._cn_day(100) == "一百" and CuihuHUD._cn_day(103) == "一百零三" and CuihuHUD._cn_day(112) == "一百一十二" and CuihuHUD._cn_day(12) == "十二", "counts_past_a_hundred_days")
	check.call(map.veg_mats.has(CragFlora.material()) and map.veg_mats.any(func(m: ShaderMaterial) -> bool: return m.shader.resource_path.ends_with("ground_tuft.gdshader")), "cliff_grass_follows_the_seasons")

	# ---------- 5e. 洛阳一路走到武当：到了江边自己上船，过江接着走，路过的日子和图上说的对得上
	router.travel_to(MAP, "from_luoyang", true)
	await _settle(tree)
	map = router.active_region_node as RegionWorldMap
	router.encounters_off = true
	map.folk.refresh_bands()
	for id: String in [WUDANG, CUIHU, PASS, GATE]:
		router.visited_regions[id] = true
	gs.set_flag(WorldMapTrip.WALKED, 0.0, false)
	gs.global_flags.erase(WorldMapTrip.SEEN + "xiangyang")
	var days_w := map.trip.days_to("wudang")
	var left := EscortFate.day_of(gs.world_calendar)
	var set_out := map.trip.go_to("wudang")
	var rode := [0, 0.0]
	for _i in range(60 * 50):
		if router.current_region_id != MAP or router.is_transition_busy():
			break
		await tree.physics_frame
		if map.ferry.riding:
			rode[0] += 1
			rode[1] = maxf(rode[1], absf(player.position.y - map.ferry.boat.position.y))
	left = EscortFate.day_of(gs.world_calendar) - left
	await _arrive(tree, router)
	check.call(set_out and rode[0] > 60 and rode[1] < 1.5 and router.current_region_id == WUDANG and not player.controls_locked and not player.use_forced_input, "ferry_and_road_reach_wudang", str([set_out, rode, router.current_region_id]))
	check.call(absi(days_w - left) <= 1 and days_w >= 3 and gs.has_flag(WorldMapTrip.SEEN + "xiangyang"), "wudang_takes_days", "图上说 %d 天，走了 %d 天" % [days_w, left])

	# ---------- 5f. 武当下山、翠湖出村都站到大路上；渡口按 [E] 过江；客船三天到翠湖
	await main_node._push_direction(RegionWudangGate.AT + Vector3(4.2, 0.0, 16.2), Vector2(0.0, 1.0), 90)
	await _arrive(tree, router)
	map = router.active_region_node as RegionWorldMap
	check.call(router.current_region_id == MAP and _hero(player).distance_to(Vector2(138.6, 140.9)) < 2.5, "wudang_leads_to_the_road", str(player.position))
	router.encounters_off = false # 夜里跟着人走时不认渡口，这里放开
	player.set_pose(_at(map.ferry.land[1]), 3, 0)
	map.ferry.wait_near_hero()
	await _settle(tree)
	var offered := str(dq.get_nearest_interactable().get("id", "")) == WorldMapFerry.POINT_ID
	dq.try_interact_nearby(true)
	var aboard := map.ferry.riding and player.controls_locked
	for _i in range(90):
		await tree.physics_frame
	sv._write_slot("slot_1")
	var mid: Array = sv.build_slot("slot_1").system_states[SaveManager.WORLD_KEY]["pos"]
	check.call(map.ferry.riding and WorldMapLand.off_water(_hero(player)) < 0.0 and not sv.can_save() and not main_node.menu_pages.can_open() and Vector2(mid[0], mid[2]).distance_to(map.ferry.land[1]) < 0.1, "no_saving_or_menus_on_the_water", str([map.ferry.riding, sv.can_save(), mid]))
	for _i in range(60 * 10):
		if not map.ferry.riding:
			break
		await tree.physics_frame
	check.call(offered and aboard and _hero(player).distance_to(map.ferry.land[0]) < 0.1 and not player.controls_locked and WorldMapLand.can_walk(_hero(player)) and map.ferry.side == 0, "ferry_crosses_the_river", str([offered, aboard, player.position]))
	# 江心直接关窗口留下的档，读回来站在上船的岸边，船也在这一岸
	var resumed := sv.load_slot("slot_1", true) == "ok"
	await _settle(tree)
	map = router.active_region_node as RegionWorldMap
	check.call(resumed and _hero(player).distance_to(map.ferry.land[1]) < 0.1 and map.ferry.side == 1 and not player.controls_locked, "closing_mid_river_resumes_on_the_bank", str([resumed, player.position]))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sv.slot_path("slot_1")))
	# 站在岸边点同一岸的地方，不会被船送到对岸：落脚点和靠水的几步都试
	router.encounters_off = true
	map.folk.refresh_bands()
	var ferried: Array[String] = []
	var tried := 0
	for bank in range(2):
		for off: Vector2 in [Vector2.ZERO, Vector2(0.6, 0.0), Vector2(-0.6, 0.0), Vector2(0.0, 0.6), Vector2(1.3, 0.0), Vector2(1.5, 0.0), Vector2(-0.5, -0.45), Vector2(-1.2, -0.4)]: # 后四个离得最近的路点在水里
			var foot: Vector2 = map.ferry.land[bank] + off
			if not WorldMapLand.can_walk(foot):
				continue
			tried += 1
			player.set_pose(_at(foot), 3, 0)
			map.ferry.wait_near_hero()
			await tree.physics_frame
			map.trip.go_to(["luoyang", "wudang"][bank])
			var began := _hero(player)
			for _i in range(45):
				await tree.physics_frame
			if map.ferry.riding or _hero(player).distance_to(began) < 0.5:
				ferried.append(str([bank, off]))
				while map.ferry.riding:
					await tree.physics_frame
			map.trip.stop()
	check.call(tried >= 6 and ferried.is_empty(), "same_bank_trips_stay_ashore", str([tried, ferried]))
	router.encounters_off = false
	# 自动赶路快到渡口时自己按了 [E]：过了江就停下，不会又坐回来
	player.set_pose(_at(map.ferry.land[1] + Vector2(1.2, 0.3)), 3, 0)
	map.ferry.wait_near_hero()
	await _settle(tree)
	map.trip.go_to("luoyang")
	await tree.physics_frame
	var by_hand := map.interact_point(WorldMapFerry.POINT_ID)
	var let_go := map.trip.goal == "" and not player.use_forced_input
	for _i in range(60 * 8):
		await tree.physics_frame
	check.call(by_hand and let_go and not map.ferry.riding and map.ferry.side == 0 and _hero(player).distance_to(map.ferry.land[0]) < 0.1 and sv.can_save(), "boarding_by_hand_ends_auto_walk", str([by_hand, let_go, map.ferry.side, player.position]))
	# 从江南点洛阳：自己上船，到了城门口
	player.set_pose(_at(map.ferry.land[1] + Vector2(1.2, 0.3)), 3, 0)
	map.ferry.wait_near_hero()
	await _settle(tree)
	router.encounters_off = true
	map.folk.refresh_bands()
	map.trip.go_to("luoyang")
	var north := false
	for _i in range(60 * 50):
		if router.current_region_id != MAP or router.is_transition_busy():
			break
		await tree.physics_frame
		north = north or map.ferry.riding
	await _arrive(tree, router)
	check.call(north and router.current_region_id == GATE and not player.controls_locked, "auto_walk_goes_north_too", router.current_region_id)
	router.travel_to(MAP, "from_wudang", true)
	await _settle(tree)
	map = router.active_region_node as RegionWorldMap
	router.encounters_off = false
	player.set_pose(_at(Vector2(182.2, 139.9)), 2, 0)
	await _settle(tree)
	var sailed := EscortFate.day_of(gs.world_calendar)
	dq.try_interact_nearby(true)
	await _arrive(tree, router)
	check.call(router.current_region_id == CUIHU and EscortFate.day_of(gs.world_calendar) - sailed == 3, "boat_to_cuihu_takes_three_days", router.current_region_id)
	var by_boat: Array = (router.get_region_data(CUIHU)["portals"] as Array).filter(func(p: Dictionary) -> bool: return p["portal_id"] == "portal_to_wudang")
	sailed = EscortFate.day_of(gs.world_calendar)
	router.interact_portal(by_boat[0], true)
	await _settle(tree)
	check.call(router.current_region_id == WUDANG and EscortFate.day_of(gs.world_calendar) - sailed == 3, "boat_to_wudang_takes_three_days", router.current_region_id)
	router.travel_to(CUIHU, "default", true)
	await _settle(tree)
	player.set_pose(Vector3(-43.0, 0.67, -3.2), 3, 0)
	await _settle(tree)
	dq.try_interact_nearby(true)
	await _arrive(tree, router)
	map = router.active_region_node as RegionWorldMap
	check.call(router.current_region_id == MAP and _hero(player).distance_to(Vector2(289.8, 138.6)) < 0.6, "cuihu_leads_to_the_road", str(player.position))

	# ---------- 5g0. 山口两头的入口把路堵严了，贴着边也绕不过去；路网接得上；野兽的格子没拿错
	var leaks: Array[String] = []
	for id: String in ["portal_map_heifeng", "portal_map_heifeng_east"]:
		if _slips_past(router, id):
			leaks.append(id)
	check.call(leaks.is_empty(), "no_way_round_the_pass", str(leaks))
	check.call(WorldMapFolk._beast_cell("road_tiger", "beast_tiger") == [160, 128] and WorldMapFolk._beast_cell("road_wolves", "beast_wolf") == [128, 112], "beasts_use_their_own_cells")

	# ---------- 5g. 黑风官道没走通，赶路到山口就得进去；拦路的打跑了，下回直接穿过去
	router.encounters_off = true
	map.folk.refresh_bands()
	router.cleared_encounters.erase(ROADBLOCK)
	map.trip.go_to("luoyang")
	for _i in range(60 * 30):
		if router.current_region_id != MAP or router.is_transition_busy():
			break
		await tree.physics_frame
	await _arrive(tree, router)
	var held := router.current_region_id == PASS and player.position.x > 0.0
	router.cleared_encounters[ROADBLOCK] = true
	router.travel_to(MAP, "from_heifeng_east", true)
	await _settle(tree)
	map = router.active_region_node as RegionWorldMap
	map.trip.go_to("luoyang")
	for _i in range(60 * 30):
		if router.current_region_id != MAP or router.is_transition_busy():
			break
		await tree.physics_frame
	await _arrive(tree, router)
	check.call(held and router.current_region_id == GATE, "open_pass_lets_you_through", str([held, router.current_region_id]))
	router.travel_to(MAP, "from_luoyang", true)
	await _settle(tree)
	map = router.active_region_node as RegionWorldMap
	router.encounters_off = false
	map.folk.refresh_bands()

	# ---------- 6. 行人都在路上走；路和空地不会被南边的树挡住
	var strayed: Array[String] = []
	for _i in range(200):
		map.folk.tick(0.25)
		for w: Dictionary in map.folk.walkers:
			var a: CutsceneActor = w["actor"]
			if WorldMapLand.off_road(Vector2(a.position.x, a.position.z)) > 0.9 and not a.name in strayed:
				strayed.append(a.name)
	check.call(strayed.is_empty() and map.folk.walkers.size() >= 5, "travellers_keep_to_the_road", str(strayed))
	for n: Node in map.get_node("Trees").get_children():
		hidden.append_array([] if n is MultiMeshInstance3D else [str(n.name)])
	var roots: PackedVector3Array = map.get_meta("tree_roots")
	for r in roots:
		if RegionWorldMap.hides_walkers(Vector2(r.x, r.z), 1.4):
			hidden.append("%.1f,%.1f" % [r.x, r.z])
	check.call(hidden.is_empty() and roots.size() > 400, "no_tree_hides_the_road", "%d 棵 %s" % [roots.size(), hidden.slice(0, 5)])

	# ---------- 7. 缩小的模型，一个像素还和人差不多粗
	var fine: Array[String] = []
	for key: String in MiniModels.pixel_sizes:
		var mpp: float = MiniModels.pixel_sizes[key]
		if mpp < TextureLoader.WORLD_PIXEL_SIZE * 0.55 or mpp > TextureLoader.WORLD_PIXEL_SIZE * 1.8:
			fine.append("%s=%.4f" % [key, mpp])
	check.call(fine.is_empty() and MiniModels.pixel_sizes.size() > 12, "miniatures_keep_the_pixel_size", str(fine))

	# ---------- 8. 在小图里打开全图：知道自己在哪，不能点着走
	await _unlocked(main_node)
	router.travel_to(GATE, "from_road", true)
	await _settle(tree)
	pages.open("map")
	var mp := pages.map_page
	var at_city := mp.hero_at.distance_to(Vector2(168.0, 84.0)) < 0.1 and mp.place_btns.size() == (WorldMapLand.config["places"] as Array).size()
	mp.pick("heifeng")
	check.call(at_city and pages.is_open and mp.note.text.contains("大路"), "page_knows_where_you_are", "%s %s %s" % [mp.hero_at, pages.is_open, mp.note.text])
	pages.close()

	if fails.is_empty():
		print("[WORLD_MAP_VERIFY_PASS] All %d world map checks passed!" % passed[0])
		tree.quit(0)
	else:
		print("[WORLD_MAP_VERIFY_FAIL] %s" % ", ".join(fails))
		tree.quit(1)


static func _unlocked(main_node: Node3D) -> void:
	for _i in range(1200):
		if not main_node.is_battle_transition_locked():
			return
		await main_node.get_tree().process_frame


static func _hero(player: PlayerController) -> Vector2:
	return Vector2(player.position.x, player.position.z)


static func _at(p: Vector2) -> Vector3:
	return WorldMapLand.on_ground(p)


static func _settle(tree: SceneTree) -> void:
	for _i in range(3):
		await tree.physics_frame


static func _arrive(tree: SceneTree, router: WorldRouter) -> void:
	await _settle(tree)
	for _i in range(400):
		if not router.is_transition_busy():
			break
		await tree.process_frame
	await _settle(tree)


## 不碰到这个入口的圈，能不能从山口西边走到东边（每 0.2 米一格铺开找）
static func _slips_past(router: WorldRouter, portal_id: String) -> bool:
	var ring := {}
	for p: Dictionary in router.get_region_data(MAP)["portals"]:
		if p["portal_id"] == portal_id:
			ring = p
	var at := Vector2(ring["trigger_pos"][0], ring["trigger_pos"][2])
	var start := Vector2i(1108, 565) # (221.6, 113.0)
	var seen := {start: true}
	var todo: Array[Vector2i] = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		var here := Vector2(c) * 0.2
		if here.distance_to(Vector2(234.6, 117.6)) < 0.5:
			return true
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			var p := Vector2(n) * 0.2
			if seen.has(n) or p.x < 215.0 or p.x > 240.0 or p.distance_to(at) < float(ring["trigger_radius"]) or not WorldMapLand.can_walk(p):
				continue
			seen[n] = true
			todo.append(n)
	return seen.size() < 20 # 起点就走不动，等于没查
