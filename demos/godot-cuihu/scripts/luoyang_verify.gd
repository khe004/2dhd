class_name LuoyangVerify
extends RefCounted

## 洛阳城门禁 --verify-luoyang：从黑风官道进出城、21 个交互点、三扇门、集市声、路人、旧存档挪位置、进出战斗、不漏节点。
## 场景本身（走得通、看得见人、像素密度、灯火）在 luoyang_square_verify.gd，三处内景在 luoyang_interiors_verify.gd。

const C01 := "C01_luoyang_city"
const T01 := "T01_watertown_proto"
const T02 := "T02_heifeng_road_proto"
const GATE := "C01_ly_south_gate"
const IDS := ["inn", "shuyuan", "notice_board", "wuguan", "cloth_shop", "apothecary", "escort_bureau", "north_gate", "liushanmen", "blacksmith", "stall_fruit", "stall_snack", "teahouse", "stall_curio", "stall_silk", "east_gate_locked", "west_pawnshop", "west_grocer", "west_lane_arch", "west_courtyard", "dark_market_gate"]
## 错落布局之前各家店门口的位置，和往街上走两步的地方（镖局门口绕开站着的赵镖头）
const OLD_DOORS := [
	[Vector3(-30.9, 4.75, -30.5), Vector2(-30.4, -26.4)], [Vector3(-21.6, 4.75, -30.5), Vector2(-19.8, -26.0)], [Vector3(-10.1, 4.45, -30.6), Vector2(-8.2, -26.4)],
	[Vector3(11.0, 5.2, -31.7), Vector2(9.6, -27.0)], [Vector3(-9.0, 0.9, -6.7), Vector2(-10.4, -1.8)], [Vector3(13.2, 0.6, -6.1), Vector2(12.4, -2.4)], [Vector3(49.3, 0.6, -6.3), Vector2(48.4, -2.6)],
	[Vector3(71.4, 0.15, -6.0), Vector2(70.0, -2.0)], [Vector3(-35.5, 0.6, -6.0), Vector2(-36.4, -2.8)], [Vector3(-67.0, 0.3, -6.0), Vector2(-65.4, -2.8)],
	[Vector3(-29.2, 4.75, -30.6), Vector2(-28.0, -25.4)], # 老布庄台基东头，现在是晾布架后面的死角
]
const DOOR_PORTALS := {"inn": "portal_enter_inn", "shuyuan": "portal_enter_shuyuan", "wuguan": "portal_enter_wuguan"}
const DEV_WORDS := ["暂未开放", "占位", "TODO", "PR", "Phase", "任务"]
## 旧洛阳里站的地方 -> 新图的出生点、存档列表里的街名
const OLD_SPOTS := [
	["plaza", Vector3(-1.2, 0.0, 3.2), "plaza", "中央广场"], ["south_road", Vector3(0.0, 0.0, 12.0), "plaza", "中央广场"],
	["north_street", Vector3(4.0, 0.0, -25.0), "north_entry", "北街"], ["east_market", Vector3(37.9, 0.0, -1.0), "east_entry", "东市"],
	["west_street", Vector3(-29.0, 0.0, -0.8), "west_entry", "西坊"], ["dark_market", Vector3(-38.4, 0.0, -24.0), "west_entry", "西坊"],
]


## 定鼎门外（看板 #62）：从官道过来，三个人都搭得上话，头一回看见城楼只演一次，过桥走进门洞就进城；原路也回得去
static func _south_gate(main_node: Node3D, check: Callable) -> void:
	var tree := main_node.get_tree()
	var player: PlayerController = main_node.player
	var router: WorldRouter = main_node.world_router
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager
	var cs: CutscenePlayer = main_node.cutscene_player
	var map := router.active_region_node as RegionLuoyangSouthGate
	var spawns: Dictionary = router.get_region_data(GATE)["spawns"]
	check.call(router.current_region_id == GATE and map != null and player.position.distance_to(_v3(spawns["from_road"]["pos"])) < 0.05, "road_leads_to_the_gate", router.current_region_id)
	if map == null:
		return
	var bad: Array[String] = []
	for sid: String in spawns:
		var at := _v3(spawns[sid]["pos"])
		if not main_node.save_manager.can_stand_at(at) or not router.get_nearby_portal(at).is_empty():
			bad.append(sid)
	for p: Dictionary in RegionLuoyangSouthGate.POINTS:
		var c: Vector3 = p["pos"]
		var near := false
		for k in range(16):
			var spot := c + Vector3(sin(TAU * k / 16.0), 0.0, cos(TAU * k / 16.0)) * float(p["radius"]) * 0.8
			if main_node.save_manager.can_stand_at(spot) and str(map.get_nearby_point(spot).get("id", "")) == str(p["id"]):
				near = true
				player.set_pose(spot, 3, 0)
				break
		await _frames(tree)
		dq.try_interact_nearby(true)
		var line: String = LuoyangPoints.TEXT.get(p["id"], "")
		if not near or not map.points.is_open() or line == "" or line.length() > 60 or DEV_WORDS.any(func(w: String) -> bool: return line.contains(w)):
			bad.append(str(p["id"]))
		map.points.close()
	check.call(bad.is_empty(), "gate_people_can_be_reached", str(bad))
	check.call(main_node.atmosphere_system.region_roofs.covers(RegionLuoyangSouthGate.SHED + Vector3(0.0, 0.05, 0.0)) and not main_node.atmosphere_system.region_roofs.covers(Vector3(0.0, RegionLuoyangSouthGate.NORTH + 0.05, 0.0)), "tea_shed_keeps_the_snow_off")

	# 走到河边，镜头抬起来看城楼；看过就不再演
	var trig: Dictionary = (cs.triggers as Array).filter(func(t: Dictionary) -> bool: return str(t["scene"]) == "ly_first_sight")[0]
	player.set_pose(Vector3(0.6, 0.0, 13.0), 3, 0)
	var seen := cs.seen_flag("ly_first_sight")
	var before := router.visited_regions.duplicate()
	router.visited_regions[C01] = true # 进过城的旧存档：从城里往外走，不回头补看
	var old_save := cs.check_triggers()
	router.visited_regions.erase(C01)
	player.set_pose(_v3(spawns["from_road"]["pos"]), 3, 0)
	var too_soon := cs.check_triggers()
	player.set_pose(Vector3(0.6, 0.0, 13.0), 3, 0)
	var opened := cs.check_triggers() and cs.is_playing
	cs.skip()
	for _i in range(60):
		if not cs.is_playing:
			break
		cs.tick(1.0 / 30.0)
	check.call(not old_save and not too_soon and opened and not cs.is_playing and not player.controls_locked and bool(main_node.game_state.get_flag(seen, false)) and not cs.check_triggers(), "first_sight_by_the_moat", str([old_save, too_soon, opened]))
	router.visited_regions = before
	cs.play("ly_first_sight")
	var top := 0.0
	for _i in range(600):
		if not cs.is_playing:
			break
		cs.tick(1.0 / 30.0)
		top = maxf(top, (cs.camera_pose()["target"] as Vector3).y)
	check.call(top > 7.0 and not cs.is_playing and not player.controls_locked and bool(trig["once"]) and bool(main_node.game_state.get_flag(cs.seen_flag("ly_first_sight"), false)), "first_sight_looks_up_once", "看到 %.1f 米高" % top)

	player.set_pose(_v3(spawns["from_road"]["pos"]), 3, 0)
	await _frames(tree)
	var back: Array = await WudangWildVerify._walk(main_node, [Vector2(3.4, 17.2)])
	await _frames(tree)
	var south := str(dq.get_nearest_interactable().get("id", ""))
	dq.try_interact_nearby(true)
	await _frames(tree)
	for _i in range(240):
		if not router._transition_busy:
			break
		await tree.process_frame
	check.call(back[0] == null and south == "portal_gate_to_road" and router.current_region_id == "W00_world_map", "road_south_goes_to_world_map", "%s %s" % [south, router.current_region_id])
	router.travel_to(GATE, "from_road", true)
	await _frames(tree)
	map = router.active_region_node as RegionLuoyangSouthGate
	map.ambient.step_simulation(0.1)
	var sunk: Array[String] = []
	for npc: Dictionary in map.ambient._npcs:
		var holder := npc["node"] as Node3D
		if absf(map.sample_walkable_height(Vector2(holder.position.x, holder.position.z)) - holder.position.y) > 0.03:
			sunk.append("%s %.2f" % [holder.name, holder.position.y])
	check.call(sunk.is_empty(), "walkers_on_the_ground", str(sunk))
	var grain: Array[String] = []
	var density := PixelDensityAudit.collect(map)
	for key: String in density:
		var k := float(density[key]["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if k < PixelDensityAudit.MIN_RATIO or k > PixelDensityAudit.MAX_RATIO:
			grain.append("%s %.2f" % [key, k])
	check.call(grain.is_empty() and main_node._count_linear_filtered_world_mats(map) == 0, "gate_pixel_density", str(grain))
	var walk: Array = await WudangWildVerify._walk(main_node, [Vector2(1.8, 12.6), Vector2(2.0, 9.6), Vector2(2.0, 3.0), Vector2(1.2, -4.0), Vector2(1.0, -5.4)])
	player.use_forced_input = true
	player.forced_input = Vector2(0.0, -1.0)
	for _i in range(240):
		if router.current_region_id != GATE:
			break
		await tree.physics_frame
	player.forced_input = Vector2.ZERO
	player.use_forced_input = false
	for _i in range(240):
		if not router._transition_busy:
			break
		await tree.process_frame
	await _frames(tree)
	check.call(walk[0] == null and float(walk[1]) < 0.09 and router.current_region_id == C01, "over_the_bridge_into_the_city", "%s 最大一步 %.3f %s" % [walk[0], walk[1], router.current_region_id])


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[LUOYANG_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[LUOYANG_FAIL] %s %s" % [label, detail])
	var player: PlayerController = main_node.player
	var router: WorldRouter = main_node.world_router
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	var am: AudioManager = main_node.get_node("AudioManager")
	var sv: SaveManager = main_node.save_manager
	var children := main_node.get_child_count()
	check.call(router.validate_data().is_empty(), "regions_json_valid", str(router.validate_data()))

	# 从黑风官道西头上大路，走到大地图上的城门口
	router.travel_to(T02, "from_west", true)
	await _frames(tree)
	player.set_pose(Vector3(-15.70, 0.65, 1.50), 1, 0)
	await _frames(tree)
	dq.try_interact_nearby(true)
	await _frames(tree)
	var on_road := router.current_region_id == "W00_world_map"
	router.travel_to("W00_world_map", "from_luoyang", true)
	await _frames(tree)
	player.set_pose(Vector3(168.0, 0.6, 91.5), 3, 0)
	await _frames(tree)
	for _i in range(240):
		if not router._transition_busy:
			break
		await tree.process_frame
	check.call(on_road and router.current_region_id == GATE, "world_map_between_the_pass_and_the_city", str(on_road))
	await _south_gate(main_node, check)
	var city := router.active_region_node as RegionLuoyangCity
	var spawns: Dictionary = router.get_region_data(C01)["spawns"]
	check.call(router.current_region_id == C01 and city != null and player.position.distance_to(_v3(spawns["from_east_road"]["pos"])) < 0.05, "enter_from_heifeng_road", "%s %s" % [router.current_region_id, player.position])
	if city == null:
		tree.quit(1)
		return
	var water := main_node.get_node("Environment/CuihuWater") as Node3D
	check.call(not water.visible and not player.t01_native_interacts_enabled and atmo.get_season_name() == "SPRING" and str(router.get_region_data(C01)["scene_path"]) == (RegionLuoyangCity as Script).resource_path, "city_replaces_village")

	# 出生点：站得住，不紧贴着门，和旧存档换算表对得上
	var bad: Array[String] = []
	for sid: String in spawns:
		var at := _v3(spawns[sid]["pos"])
		if not sv.can_stand_at(at) or not router.get_nearby_portal(at).is_empty():
			bad.append(sid)
	for sid: String in WorldRouter.LUOYANG_MOVED:
		if not spawns.has(sid) or not _v3(spawns[sid]["pos"]).is_equal_approx(_v3(WorldRouter.LUOYANG_MOVED[sid])):
			bad.append("moved:" + sid)
	check.call(bad.is_empty(), "spawns_usable", str(bad))

	# 21 个交互点：一个不少，站得到跟前，按 E 说话，再按收起
	for a: TownAmbient in city.find_children("*", "TownAmbient", true, false):
		a.set_process(false)
	var have: Array = LuoyangPoints.POINTS.map(func(p: Dictionary) -> String: return p["id"])
	var lost := IDS.filter(func(id: String) -> bool: return not have.has(id))
	check.call(lost.is_empty() and have.size() == IDS.size(), "all_points_kept", "%d 个，缺 %s" % [have.size(), lost])
	var heard: Array[String] = []
	var on_point := func(_r: String, id: String) -> void: heard.append(id)
	router.region_point_triggered.connect(on_point)
	for p: Dictionary in LuoyangPoints.POINTS:
		var id: String = p["id"]
		var stand: Variant = _stand_near(city, sv, p)
		if stand == null:
			check.call(false, "point_" + id, "没有能站的地方")
			continue
		player.set_pose(stand, 0, 0)
		await _frames(tree)
		var near := dq.get_nearest_interactable()
		var prompt_ok: bool = near.get("type", "") == "region_point" and near.get("id", "") == id and dq._last_prompt_text.contains(p["label"])
		_press(main_node, KEY_E)
		await tree.process_frame
		var said := city.points.text_lbl.text
		var opened := city.points.is_open() and said.length() >= 10 and heard.has(id) and city.points.enter_btn.visible == DOOR_PORTALS.has(id)
		_press(main_node, KEY_E)
		await tree.process_frame
		var clean := not DEV_WORDS.any(func(w: String) -> bool: return said.contains(w))
		check.call(prompt_ok and opened and clean and not city.points.is_open(), "point_" + id, "%s %s" % [near.get("prompt", "没有提示"), said.left(14)])
	router.region_point_triggered.disconnect(on_point)
	check.call(LuoyangPoints.NOTICE_LINES.any(func(l: String) -> bool: return l.contains("黑风寨")), "notice_board_lists_bounty")
	# 走开就收起；空地上没有提示
	player.set_pose(_stand_near(city, sv, LuoyangPoints.POINTS[have.find("cloth_shop")]), 0, 0)
	await _frames(tree)
	_press(main_node, KEY_E)
	await tree.process_frame
	var was_open: bool = city.points.is_open()
	player.set_pose(_v3(spawns["plaza"]["pos"]), 0, 0)
	await _frames(tree)
	check.call(was_open and not city.points.is_open() and dq.get_nearest_interactable().is_empty() and dq._last_prompt_text == "", "walk_away_closes_dialog")

	# 暗市：夜里换成接引人，传闻轮着说；巷口的话也换
	var gate_at: Vector3 = _stand_near(city, sv, LuoyangPoints.POINTS[have.find("dark_market_gate")])
	atmo.set_dusk(true)
	player.set_pose(gate_at, 0, 0)
	await _frames(tree)
	var night_prompt := dq._last_prompt_text
	_press(main_node, KEY_E)
	await tree.process_frame
	var by_e := city.points.is_open() and LuoyangPoints.RUMORS.has(city.points.text_lbl.text)
	city.points.close()
	var rumors := {}
	for _i in range(3):
		city.points.interact("dark_market_gate")
		rumors[city.points.text_lbl.text] = true
		city.points.close()
	city.points.interact("west_lane_arch")
	var lane_night := city.points.text_lbl.text
	city.points.close()
	atmo.set_dusk(false)
	await _frames(tree)
	check.call(night_prompt.contains("接引人") and by_e and rumors.size() == 3 and lane_night == LuoyangPoints.LANE_NIGHT and dq._last_prompt_text.contains("暗市门扉"), "dark_market_talks_at_night", "%s / %s" % [night_prompt, dq._last_prompt_text])

	# 三扇门：门口按 E 直接进，台阶下说完话按 1 也能进，出来回到门前
	for id: String in DOOR_PORTALS:
		var target: String = LuoyangPoints.DOORS[id][0]
		var portal: Dictionary = router.active_portals.filter(func(d: Dictionary) -> bool: return d["portal_id"] == DOOR_PORTALS[id])[0]
		player.set_pose(_v3(portal["trigger_pos"]) + Vector3(0.0, 0.0, 0.25), 3, 0)
		await _frames(tree)
		var by_door: bool = str(dq.get_nearest_interactable().get("id", "")) == DOOR_PORTALS[id]
		dq.try_interact_nearby(true)
		await _frames(tree)
		by_door = by_door and router.current_region_id == target
		var back: bool = await _leave_room(main_node)
		city = router.active_region_node as RegionLuoyangCity
		var home := _v3(spawns["from_" + id]["pos"])
		by_door = by_door and back and player.position.distance_to(home) < 0.05
		player.set_pose(_stand_near(city, sv, LuoyangPoints.POINTS[have.find(id)]), 3, 0)
		await _frames(tree)
		_press(main_node, KEY_E)
		await tree.process_frame
		_press(main_node, KEY_1)
		for _i in range(300):
			await tree.process_frame
			if router.current_region_id == target and not router.is_transition_busy():
				break
		var by_key: bool = router.current_region_id == target
		await _frames(tree)
		check.call(am.get_ambient_target_gain("amb_luoyang_market") == 0.0, "market_quiet_inside_" + id)
		back = await _leave_room(main_node)
		city = router.active_region_node as RegionLuoyangCity
		check.call(by_door and by_key and back and player.position.distance_to(home) < 0.05, "door_" + id, "door=%s key=%s at=%s" % [by_door, by_key, player.position])

	var bgm := str(am.get_audio_stats()["current_bgm"])
	check.call(bgm == "bgm_luoyang", "luoyang_plays_its_own_track", bgm)
	# 集市声：东市响，广场小，开打就停
	var gains: Array[float] = []
	for at: Vector3 in [Vector3(0.0, -0.45, 4.4), Vector3(49.0, 0.0, -1.8), Vector3(24.4, 4.0, -26.9), Vector3(-46.0, 0.0, -2.2)]:
		player.set_pose(at, 0, 0)
		await _frames(tree)
		gains.append(am.get_ambient_target_gain("amb_luoyang_market"))
	am.set_battle_mode(true, true)
	var mute := am.get_ambient_target_gain("amb_luoyang_market")
	am.set_battle_mode(false, true)
	check.call(gains[0] > 0.05 and gains[1] > gains[0] + 0.3 and gains[2] < 0.35 and gains[3] < 0.35 and mute == 0.0, "market_noise", "%s mute=%.2f" % [gains, mute])

	# 路人：都在走，碰上主角就停下，让开又接着走；落叶在飘
	var folk := 0
	var still: Array[String] = []
	player.set_pose(_v3(spawns["from_east_road"]["pos"]), 0, 0)
	for a: TownAmbient in city.find_children("*", "TownAmbient", true, false):
		a.set_process(false)
		var from := a.get_npc_positions()
		for _i in range(12):
			a.step_simulation(0.1)
		var to := a.get_npc_positions()
		for i in range(from.size()):
			folk += 1
			if from[i].distance_to(to[i]) < 0.5:
				still.append("%s_%d" % [a.get_parent().name, i])
	check.call(folk >= 7 and still.is_empty(), "walkers_walk", "%d 人 %s" % [folk, still])
	var ta := city.ambient
	player.set_pose(ta.get_npc_position(0) + Vector3(0.45, 0.0, 0.0), 0, 0)
	ta.step_simulation(0.05)
	var yielded := ta.is_npc_yielding(0)
	var held := ta.get_npc_position(0)
	for _i in range(5):
		ta.step_simulation(0.1)
	yielded = yielded and held.distance_to(ta.get_npc_position(0)) < 0.02
	player.set_pose(_v3(spawns["from_east_road"]["pos"]), 0, 0)
	ta.step_simulation(0.1)
	var leaves := ta.get_leaf_emitter()
	check.call(yielded and not ta.is_npc_yielding(0) and leaves != null and leaves.amount >= 100, "walkers_yield_and_leaves_ready")

	# 城里跟着年历换季：天色、落叶、摊主的话一起换；城里的光比全游戏那套淡，出了城就还回去
	var suns: Array[Color] = []
	var said := {}
	var by_season: Array[String] = []
	for k in range(4):
		_set_season(main_node, k)
		await _frames(tree)
		suns.append(main_node.sun_light.light_color)
		for id: String in LuoyangPoints.SEASON_TEXT:
			said[city.points._text(id)] = true
		if atmo.get_season_name() != SectStoryDirector.SEASON_IDS[k] or city.points.season != k or leaves.emitting != (k == 2) or leaves.visible != (k == 2):
			by_season.append(SectStoryDirector.SEASON_IDS[k])
	check.call(by_season.is_empty() and said.size() == LuoyangPoints.SEASON_TEXT.size() * 4, "city_follows_calendar", "%s 不同的话 %d 句" % [by_season, said.size()])
	_set_season(main_node, 2)
	await _frames(tree)
	main_node.call("_enter_battle_immediate")
	var in_fight: Color = main_node.sun_light.light_color
	main_node.call("_exit_battle_immediate")
	await _frames(tree)
	check.call(in_fight.is_equal_approx(suns[2]) and main_node.sun_light.light_color.is_equal_approx(suns[2]), "battle_keeps_the_city_light", "%s 打完 %s" % [in_fight, main_node.sun_light.light_color])
	atmo.set_region_season_palette({})
	var common: Color = main_node.sun_light.light_color
	atmo.set_region_season_palette(RegionLuoyangCity.SEASON_PALETTE)
	check.call(minf(suns[2].b, common.b) > 0.70 and suns[2].b < suns[3].b, "autumn_light_not_yellow", "城里 %s，全游戏 %s" % [suns[2], common])

	# 落叶不进倒影，颜色是秋色、没有混进白的，一头一尾透明
	var white := 0
	for i in range(21):
		white += int(leaves.color_initial_ramp.sample(i / 20.0).b > 0.4)
	var ramp := leaves.color_ramp
	check.call(leaves.layers == WaterSystem.LAYER_MAIN_ONLY and white == 0 and ramp.sample(0.0).a < 0.05 and ramp.sample(0.5).a > 0.8 and ramp.sample(1.0).a < 0.05, "leaves_look_autumn", "白的 %d" % white)
	# 街上走动的人是实心的
	var people: Array[Node3D] = []
	for n in ta.get_node("Pedestrians").get_children():
		people.append(n as Node3D)
	var ghosts := await SolidPersonVerify.ghosts(main_node, people)
	check.call(people.size() == ta.get_npc_count() and ghosts.is_empty(), "walkers_are_solid", "%d 人 %s" % [people.size(), ghosts])

	# 对白开着：变天就收；Esc 只收对白；门口对白开着时进战斗，框要收掉，按 1 不能把人送进屋
	var inn_at: Vector3 = _stand_near(city, sv, LuoyangPoints.POINTS[have.find("inn")])
	player.set_pose(inn_at, 3, 0)
	await _frames(tree)
	city.points.interact("inn")
	atmo.set_dusk(true)
	await _frames(tree)
	var by_dusk := not city.points.is_open()
	atmo.set_dusk(false)
	await _frames(tree)
	city.points.interact("inn")
	_press(main_node, KEY_ESCAPE)
	var by_esc: bool = not city.points.is_open() and not player.controls_locked
	city.points.interact("inn")
	main_node.call("_enter_battle_immediate")
	_press(main_node, KEY_1) # 当帧就按，框还没来得及收
	city.points._enter()
	await _frames(tree)
	var by_fight := not city.points.is_open() and router.current_region_id == C01 and not router.is_transition_busy()
	main_node.call("_exit_battle_immediate")
	await _frames(tree)
	check.call(by_dusk and by_esc and by_fight and not city.points.is_open() and router.current_region_id == C01, "dialog_gives_way", "dusk=%s esc=%s fight=%s" % [by_dusk, by_esc, by_fight])

	# 在被挡住的地方开打：城藏起来，战斗镜头不许改淡出状态，影子替身也藏；打完不闪。
	# 牌坊只淡到 0.15、没有替身，另找一处整个淡掉、留着影子的
	var fader := city.get_occluder_fader()
	var spots: Array[Vector2] = []
	for i in range(30):
		spots.append(Vector2(0.0, -7.0 - i * 0.25))
	var gate_id := _find_blocked(main_node, city, spots, func(id: String) -> bool: return id == "LYS_Paifang" and fader.get_fade(id) < 0.5)
	var ok_gate: bool = gate_id != "" and await _fight_keeps_fade(main_node, city, gate_id)
	spots.clear()
	for z: float in [4.4, 6.0, 2.6, 0.6, -0.6, -2.0]:
		for i in range(41):
			spots.append(Vector2(-30.0 + i * 1.5, z))
	var tree_id := _find_blocked(main_node, city, spots, func(id: String) -> bool: return fader.get_fade(id) == 0.0 and fader.has_shadow_stand_in(id))
	var ok_tree: bool = tree_id != "" and await _fight_keeps_fade(main_node, city, tree_id)
	check.call(ok_gate and ok_tree, "battle_round_trip_keeps_fade", "%s=%s %s=%s" % [gate_id, ok_gate, tree_id, ok_tree])

	# 淡出、留影子、停一会儿再淡入：一步步推进，中间没有 await，城自己的每帧不会插进来
	if tree_id != "":
		fader.restore_all()
		fader.set_blocked({tree_id: true})
		fader.advance(OccluderFader.FADE_OUT_SEC * 0.5)
		var mid_out := fader.get_fade(tree_id)
		fader.advance(OccluderFader.FADE_OUT_SEC)
		var gone := fader.get_fade(tree_id) == 0.0 and fader.has_shadow_stand_in(tree_id)
		fader.set_blocked({})
		fader.advance(OccluderFader.HOLD_SEC * 0.5)
		var hold := fader.get_fade(tree_id) == 0.0
		fader.advance(OccluderFader.HOLD_SEC)
		fader.advance(OccluderFader.FADE_IN_SEC * 0.5)
		var mid_in := fader.get_fade(tree_id)
		fader.advance(OccluderFader.FADE_IN_SEC)
		check.call(absf(mid_out - 0.5) < 0.05 and gone and hold and absf(mid_in - 0.5) < 0.05 and fader.get_fade(tree_id) == 1.0 and not fader.has_shadow_stand_in(tree_id), "occluder_fades_holds_returns", "%s 淡出 %.2f 淡入 %.2f" % [tree_id, mid_out, mid_in])

	# 南头出城，真的走过去
	router.travel_to(C01, "from_east_road", true)
	await _frames(tree)
	var walk: Array = await WudangWildVerify._walk(main_node, [Vector2(0.0, 16.0), Vector2(0.0, 21.0), Vector2(2.4, 23.6)]) # 贴着路边走到底，也得出得去
	await _frames(tree)
	var out := dq.get_nearest_interactable()
	dq.try_interact_nearby(true)
	await _frames(tree)
	check.call(walk[0] == null and str(out.get("id", "")) == "portal_south_gate_to_heifeng" and router.current_region_id == GATE and player.position.distance_to(_v3(router.get_region_data(GATE)["spawns"]["from_city"]["pos"])) < 0.05, "leave_by_south_end", "%s %s" % [out.get("prompt", ""), router.current_region_id])

	# 旧洛阳里存的档：挪到新图对应的街口，存档列表写对街名；新档原样读回来，不再挪
	SaveVerify._wipe()
	for o: Array in OLD_SPOTS:
		router.travel_to(C01, "plaza", true)
		await _frames(tree)
		sv.save_slot("slot_1")
		var text := FileAccess.get_file_as_string(sv.slot_path("slot_1"))
		var d: Dictionary = JSON.parse_string(text)
		var w: Dictionary = d["system_states"]["world"]
		w.erase("luoyang_layout")
		w["pos"] = [o[1].x, o[1].y, o[1].z]
		w["spawn_id"] = "from_wuguan"
		SaveVerify._write(sv.slot_path("slot_1"), JSON.stringify(d))
		var shown := str(sv.describe_slot("slot_1").get("region_name", ""))
		router.travel_to(T01, "default", true)
		var res := sv.load_slot("slot_1", true)
		await _frames(tree)
		check.call(res == "ok" and router.current_region_id == C01 and router.current_spawn_id == o[2] and player.position.distance_to(_v3(spawns[o[2]]["pos"])) < 0.05 and shown.ends_with("·" + o[3]) and router._shown_area == o[3], "old_save_" + o[0], "%s %s" % [shown, player.position])
	var mine := Vector3(24.4, 4.0, -26.9)
	player.set_pose(mine, 0, 0)
	await _frames(tree)
	sv.save_slot("slot_2")
	router.travel_to(T01, "default", true)
	var again := sv.load_slot("slot_2", true)
	await _frames(tree)
	check.call(again == "ok" and player.position.distance_to(mine) < 0.1, "new_save_stays_put", str(player.position))
	# 错落布局之前，停在老店门口存的档：挪到门前街面上，走得开，不能卡在新的墙和台子里
	var trapped: Array[String] = []
	for o: Array in OLD_DOORS:
		router.travel_to(C01, "plaza", true)
		await _frames(tree)
		sv.save_slot("slot_2")
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(sv.slot_path("slot_2")))
		raw["system_states"]["world"]["luoyang_layout"] = 2
		raw["system_states"]["world"]["pos"] = [o[0].x, o[0].y, o[0].z]
		SaveVerify._write(sv.slot_path("slot_2"), JSON.stringify(raw))
		router.travel_to(T01, "default", true)
		var loaded := sv.load_slot("slot_2", true)
		await _frames(tree)
		var street := absf(player.position.z - (-26.4 if o[0].z < -20.0 else -2.4)) < 0.1 and absf(player.position.x - o[0].x) < 0.1
		if loaded != "ok" or router.current_region_id != C01 or not street or (await WudangWildVerify._walk(main_node, [o[1]]))[0] != null:
			trapped.append("%s -> %s" % [o[0], player.position])
	check.call(trapped.is_empty(), "old_shop_doors_do_not_trap", str(trapped))
	var kept := true # 街面、长坡、幽巷、城门前没动过，不该挪
	for at: Array in [[24.4, 4.0, -26.9], [0.0, 1.3, -10.6], [-56.0, -0.9, -16.0], [81.0, 0.0, -8.0], [0.0, 4.0, -34.0], [48.0, -1.2, 5.6]]:
		var moved: Dictionary = WorldRouter.upgrade_world({"region_id": C01, "spawn_id": "plaza", "pos": at, "luoyang_layout": 2})
		kept = kept and moved["pos"] == at and int(moved["luoyang_layout"]) == WorldRouter.LUOYANG_LAYOUT
	for o: Array in OLD_DOORS: # 样板街那一版的存档也一样挪
		var old: Dictionary = WorldRouter.upgrade_world({"region_id": C01, "spawn_id": "plaza", "pos": [o[0].x, o[0].y, o[0].z], "luoyang_layout": 3})
		kept = kept and absf(float(old["pos"][2]) - (-26.4 if o[0].z < -20.0 else -2.4)) < 0.01
	check.call(kept, "unmoved_spots_stay")
	# 铺面往后退，原来屋后的树容易留在屋里：四个街区的树都不许落在铺面和民居的墙里
	var inside: Array[String] = []
	var walls: Array[Rect2] = []
	var trees: Array[Array] = []
	for block: GDScript in [RegionLuoyangCity, RegionLuoyangEastMarket, RegionLuoyangNorthStreet, RegionLuoyangWestWard]:
		var consts := block.get_script_constant_map()
		var at: Vector3 = consts["AT"] if consts.has("AT") else Vector3.ZERO
		for s: Array in consts["SHOPS"]:
			walls.append(Rect2(at.x + float(s[1]) - float(s[6]), at.z + float(s[2]) - float(s[7]), 2.0 * float(s[6]), s[7]).grow(0.2))
		for list: String in ["HOUSES", "SLOPE_HOUSES", "BACK_HOUSES", "EAST_BACK"]:
			for h: Array in consts.get(list, []):
				var size: Vector2 = {"LYS_Inn": Vector2(5.9, 5.8), "LYS_Wuguan": Vector2(5.4, 5.5), "LYS_HouseA": Vector2(4.0, 4.0), "LYS_HouseB": Vector2(3.6, 4.0)}.get(h[0], Vector2(2.4, 4.0))
				walls.append(Rect2(at.x + float(h[1]) - size.x, at.z + float(h[2]) - size.y, 2.0 * size.x, size.y).grow(0.2))
		for t: Array in consts["TREES"]:
			trees.append([t[0], Vector2(at.x + float(t[1]), at.z + float(t[2]))])
	for t: Array in trees:
		if walls.any(func(w: Rect2) -> bool: return w.has_point(t[1])):
			inside.append("%s %s" % [t[0], t[1]])
	check.call(inside.is_empty() and trees.size() > 60 and walls.size() > 30, "no_trees_inside_buildings", "%d 棵 %d 间 %s" % [trees.size(), walls.size(), inside])
	# 夜里下着雨、当时还写死成秋天的存档：读回来季节按年历，夜和雨不变
	router.travel_to(C01, "plaza", true)
	_set_season(main_node, 1)
	atmo.set_atmosphere_from_names("AUTUMN", "PRECIP", true, true)
	sv.save_slot("slot_2")
	router.travel_to(T01, "default", true)
	sv.load_slot("slot_2", true)
	await _frames(tree)
	check.call(atmo.get_season_name() == "SUMMER" and atmo.is_dusk and atmo.current_weather == AtmosphereSystem.Weather.PRECIP, "load_keeps_night_and_rain", "%s %s" % [atmo.get_season_name(), atmo.is_dusk])
	atmo.set_atmosphere_from_names("SUMMER", "CLEAR", false, true)
	var lit: Array[bool] = []
	for id: String in ["C01_ly_wuguan_yard", "C01_ly_inn_hall"]:
		router.travel_to(id, "from_city", true)
		await _frames(tree)
		lit.append(not atmo.region_season_palette.is_empty())
		if id == "C01_ly_wuguan_yard":
			lit.append(atmo.get_season_name() == "SUMMER")
	check.call(str(lit) == "[true, true, false]", "yard_follows_season_rooms_do_not", str(lit))
	var room: Dictionary = WorldRouter.upgrade_world({"region_id": "C01_ly_inn_hall", "spawn_id": "from_city", "pos": [-20.0, 0.0, 1.0]})
	var broken: Dictionary = WorldRouter.upgrade_world({"region_id": C01, "pos": "x"})
	check.call(room["pos"] == [-20.0, 0.0, 1.0] and broken["spawn_id"] == "plaza" and broken["pos"] == WorldRouter.LUOYANG_MOVED["plaza"], "only_old_city_saves_move")
	SaveVerify._wipe()

	# 回翠湖，不漏节点
	router.travel_to(T01, "default", true)
	await _frames(tree)
	check.call(router.active_region_node == null and water.visible and atmo.region_season_palette.is_empty() and am.get_ambient_target_gain("amb_luoyang_market") == 0.0 and main_node.get_child_count() == children, "back_to_village_no_leak", "%d -> %d" % [children, main_node.get_child_count()])
	if fails.is_empty():
		print("[LUOYANG_VERIFY_PASS] All %d luoyang city checks passed!" % passed[0])
		tree.quit(0)
	else:
		print("[LUOYANG_VERIFY_FAIL] %s" % str(fails))
		tree.quit(1)


static func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func _frames(tree: SceneTree) -> void:
	await tree.physics_frame
	for _i in range(3):
		await tree.process_frame


## 从点往南一步步退，找到第一个站得住、离它最近、又不归门管的地方
static func _stand_near(city: RegionLuoyangCity, sv: SaveManager, p: Dictionary) -> Variant:
	for dx: float in [0.0, 0.6, -0.6]:
		for i in range(8):
			var q := Vector2(p["pos"].x + dx, p["pos"].z + i * 0.2)
			var y := RegionLuoyangCity.sample_walkable_height(q)
			var at := Vector3(q.x, y, q.y)
			if y > -900.0 and city.points.find_at(at) == p["id"] and sv.can_stand_at(at) and sv.router.get_nearby_portal(at).is_empty():
				return at
	return null


## 逐个地方站过去、镜头直接到位，返回第一个合条件的遮挡物；主角停在那里
static func _find_blocked(main_node: Node3D, city: RegionLuoyangCity, spots: Array[Vector2], want: Callable) -> String:
	for q in spots:
		var y := RegionLuoyangCity.sample_walkable_height(q)
		if y < -900.0:
			continue
		var at := Vector3(q.x, y, q.y)
		(main_node.player as PlayerController).set_pose(at, 0, 0)
		main_node._on_preset_selected(0)
		main_node._snap_camera_to_preset(0)
		city.sync_camera_occlusion(main_node.cam_cur_pos, at, true)
		for id: String in city.get_occluder_fader()._entries:
			if want.call(id):
				return id
	return ""


## 开打再打完：战斗里淡出状态不变、影子替身全藏；回来后不闪回，原来有替身的还有
static func _fight_keeps_fade(main_node: Node3D, city: RegionLuoyangCity, id: String) -> bool:
	var tree := main_node.get_tree()
	var fader := city.get_occluder_fader()
	var before := fader.get_fade(id)
	var stood := fader.has_shadow_stand_in(id)
	var ok := not stood or fader.shadows_visible_count() > 0
	main_node.call("_enter_battle_immediate")
	ok = ok and not city.is_visible_in_tree()
	for _i in range(60):
		await tree.process_frame
		ok = ok and is_equal_approx(fader.get_fade(id), before) and fader.shadows_visible_count() == 0
	main_node.call("_exit_battle_immediate")
	for _i in range(30):
		await tree.process_frame
		ok = ok and fader.get_fade(id) < before + 0.01
	return ok and city.is_visible_in_tree() and fader.has_shadow_stand_in(id) == stood and (not stood or fader.shadows_visible_count() > 0)


## 把日子拨到某个季节正当中（0 春 1 夏 2 秋 3 冬）
static func _set_season(main_node: Node3D, season: int) -> void:
	var cal: Dictionary = main_node.game_state.world_calendar
	cal["season_index"] = season
	cal["day"] = GameStateStore.DAYS_PER_MONTH * 2 + 1
	(main_node.world_router as WorldRouter).refresh_atmosphere()


static func _leave_room(main_node: Node3D) -> bool:
	var router: WorldRouter = main_node.world_router
	if router.active_portals.is_empty():
		return false
	(main_node.player as PlayerController).set_pose(_v3(router.active_portals[0]["trigger_pos"]) - Vector3(0.0, 0.0, 0.3), 0, 0)
	await _frames(main_node.get_tree())
	main_node.dialogue_quest_manager.try_interact_nearby(true)
	await _frames(main_node.get_tree())
	return router.current_region_id == C01


static func _press(main_node: Node3D, key: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = down
		main_node.get_viewport().push_input(ev)
