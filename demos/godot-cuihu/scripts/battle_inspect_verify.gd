class_name BattleInspectVerify
extends RefCounted

## 看板 #131 无头门禁：--verify-battle-inspect
## 镜头能上下转、远近、复位，不出范围；查看页能打开敌我每个人，数字和战斗里真打出来的一致，
## 开着时战斗停住、按键不漏给棋盘；字不出框。


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	await tree.process_frame
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[BATTLE_INSPECT_OK] %s %s" % [label, detail])
		else:
			print("[BATTLE_INSPECT_FAIL] %s FAILED %s" % [label, detail])
			failures.append(label)

	var bm: BattleManager = main_node.get("battle_manager")
	BattleUIVerify._setup_scene(main_node)
	await tree.process_frame
	var hud := bm.hud
	var page := hud.inspect_page
	var stage := bm.stage

	# ---------- 1. 镜头
	var home: Dictionary = stage._compute_tactical_camera()
	check.call((home["pos"] as Vector3).is_equal_approx(stage.get_tactical_camera_pose_at(0.5)["pos"]), "default_pose_untouched")
	_wheel(bm, MOUSE_BUTTON_WHEEL_UP, 3)
	var up: Dictionary = stage._compute_tactical_camera()
	check.call(is_equal_approx(stage.cam_tilt, 3.0 * BattleManager.WHEEL_TILT) and up["pos"].y > home["pos"].y + 1.0 and is_equal_approx(stage.cam_zoom_t, 0.5), "wheel_raises_camera", "%.1f deg" % stage.cam_tilt)
	var was_tilt := 0.0
	var bad: Array[String] = []
	for zt: float in [0.0, 0.5, 1.0]:
		stage.cam_zoom_t = zt
		for dir: MouseButton in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_wheel(bm, dir, 40)
			var pose: Dictionary = stage._compute_tactical_camera()
			var deg := stage._measure_pitch_deg(pose["pos"], pose["target"])
			var want := BattleStage.CAM_PITCH_MAX if dir == MOUSE_BUTTON_WHEEL_UP else BattleStage.CAM_PITCH_MIN
			if absf(deg - want) > 0.5:
				bad.append("zoom %.1f: %.1f deg, want %.1f" % [zt, deg, want])
	check.call(bad.is_empty(), "tilt_stays_in_range", str(bad))
	stage.cam_zoom_t = 0.0
	stage.cam_tilt = BattleStage.CAM_PITCH_MAX - BattleStage.CAM_PITCH_CLOSE
	stage.zoom_camera(1.0)
	check.call(is_equal_approx(stage.cam_tilt, BattleStage.CAM_PITCH_MAX - BattleStage.CAM_PITCH_WIDE), "zoom_reclamps_tilt")
	stage._cinematic_target_active = true
	was_tilt = stage.cam_tilt
	_wheel(bm, MOUSE_BUTTON_WHEEL_DOWN, 2)
	_key(bm, KEY_SPACE)
	check.call(stage.cam_tilt == was_tilt, "no_turning_during_cinematic")
	stage._cinematic_target_active = false
	stage.recenter_camera()
	var pan := InputEventPanGesture.new()
	pan.delta = Vector2(0, -2)
	var was := stage.cam_tilt
	bm.handle_input(pan)
	check.call(stage.cam_tilt > was, "trackpad_scroll_tilts")
	var pinch := InputEventMagnifyGesture.new()
	pinch.factor = 1.1
	was = stage.cam_zoom_t
	bm.handle_input(pinch)
	check.call(stage.cam_zoom_t < was, "pinch_zooms_in")
	stage.cam_pan = Vector2(2, 1)
	_key(bm, KEY_SPACE)
	check.call((stage._compute_tactical_camera()["pos"] as Vector3).is_equal_approx(home["pos"]), "space_recenters")
	_wheel(bm, MOUSE_BUTTON_WHEEL_UP, 2)
	bm.enter_battle(-1, true)
	check.call(stage.cam_tilt == 0.0, "new_battle_resets_tilt")

	# 镜头抬到最高，人在画面上的高矮和平常差不多，不能压扁；平常和压低时一点不动
	var folk: Array[BattleUnit] = []
	folk.append_array(bm.all_units)
	var plain := folk.map(_tall_on_screen.bind(bm))
	check.call(folk.all(func(u: BattleUnit) -> bool: return is_equal_approx(u.scale.y, 1.0)), "normal_height_at_default_angle")
	for tilt: float in [90.0, -90.0]:
		stage.tilt_camera(tilt)
		stage.apply_camera(bm.camera, bm.water_system, 0.0, true, bm.dof_enabled)
		await main_node.get_tree().process_frame
		await main_node.get_tree().process_frame
		var off: Array[String] = []
		for i in range(folk.size()):
			var ratio: float = _tall_on_screen(folk[i], bm) / plain[i]
			if tilt > 0.0 and absf(ratio - 1.0) > 0.12 or tilt < 0.0 and not is_equal_approx(folk[i].scale.y, 1.0):
				off.append("%s %.2f" % [folk[i].name, ratio])
		check.call(off.is_empty(), "not_squashed_from_above" if tilt > 0.0 else "low_angle_untouched", str(off))
	# 抬高时第一次运功，斗气球按本来的身高做；马上重开，当场就回到平常高矮
	stage.tilt_camera(90.0)
	stage.apply_camera(bm.camera, bm.water_system, 0.0, true, bm.dof_enabled)
	await main_node.get_tree().process_frame
	await main_node.get_tree().process_frame
	var raised := bm.hero.scale.y
	var orb := QiOrbFx.new()
	bm.hero.add_child(orb)
	orb._build()
	var heart: float = orb._layers[0].position.y
	bm.enter_battle(-1, true)
	check.call(raised > 1.3 and is_equal_approx(bm.hero.scale.y, 1.0), "new_battle_resets_height_at_once", "%.2f 到 %.2f" % [raised, bm.hero.scale.y])
	var fresh := QiOrbFx.new()
	bm.hero.add_child(fresh)
	fresh._build()
	check.call(is_equal_approx(heart, fresh._layers[0].position.y), "orb_size_ignores_camera", "%.3f / %.3f" % [heart, fresh._layers[0].position.y])
	orb.queue_free()
	fresh.queue_free()
	# 观礼的众人也补高，脚底不动
	var arena := BattleStageWudang.new()
	arena._cam_cur_pos = Vector3(0, 18, 12)
	arena._current_pitch_deg = 55.0
	var viewer := MeshInstance3D.new()
	arena._spectators.append([viewer, 0.72])
	arena.stretch_figures()
	check.call(viewer.scale.y > 1.2 and is_equal_approx(viewer.position.y - PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE * viewer.scale.y, 0.72), "spectators_stand_on_their_feet", "%.2f" % viewer.scale.y)
	viewer.free()
	arena.free()

	# ---------- 2. 打开、关上
	BattleUIVerify._setup_scene(main_node)
	bm.hovered_cell = bm.dummies[0].grid_cell
	_key(bm, KEY_TAB)
	check.call(page.visible and page.unit == bm.dummies[0], "tab_opens_pointed_unit")
	_key(bm, KEY_ESCAPE)
	check.call(not page.visible, "esc_closes")
	hud.inspect_pressed.emit()
	check.call(page.visible and page.unit == bm.hero, "button_opens_hero")
	_key(bm, KEY_TAB)
	check.call(not page.visible, "tab_closes")
	bm._handle_board_left_click(bm.camera.unproject_position(BattleStage.grid_to_world(bm.dummies[1].grid_cell)))
	check.call(page.visible and page.unit == bm.dummies[1], "clicking_a_person_opens_them")
	var hits_before := [bm.phase, bm.selected_skill_idx, bm.hero.hp, bm.round_number]
	var atmo: AtmosphereSystem = main_node.get("atmosphere_system")
	var sky := [atmo.current_season, atmo.current_weather, atmo.is_dusk]
	var demo := bool(main_node.get("hud").demo_controls)
	main_node.get("hud").demo_controls = true
	for k: Key in [KEY_1, KEY_Z, KEY_R, KEY_X, KEY_B, KEY_L, KEY_C, KEY_T]:
		SaveVerify._press(main_node, k)
	main_node.get("hud").demo_controls = demo
	check.call(sky == [atmo.current_season, atmo.current_weather, atmo.is_dusk], "demo_keys_do_not_leak")
	_wheel(bm, MOUSE_BUTTON_WHEEL_UP, 1)
	check.call(page.visible and bm.is_active and hits_before == [bm.phase, bm.selected_skill_idx, bm.hero.hp, bm.round_number] and stage.cam_tilt == 0.0, "keys_do_not_leak_to_battle")
	var seen: Array[BattleUnit] = []
	for i in range(page.roster().size()):
		seen.append(page.unit)
		_key(bm, KEY_DOWN)
	check.call(seen.size() == bm.all_units.size() and page.roster().all(func(u: BattleUnit) -> bool: return seen.has(u)), "arrow_walks_everyone", "%d" % seen.size())

	# 重开、换遭遇、撤离、打输都要收起来，不能留着已经拆掉的人
	var stuck: Array[String] = []
	for how: String in ["restart", "encounter", "defeat", "exit"]:
		BattleUIVerify._setup_scene(main_node)
		page.open(bm, bm.dummies[0])
		match how:
			"restart":
				bm.restart_battle(true)
			"encounter":
				bm.set_encounter("houshan_wolves")
				bm.restart_battle(true)
			"exit":
				bm.exit_battle_immediate()
			"defeat":
				bm.hero.is_alive = false
				bm._check_battle_end()
		await tree.process_frame
		await tree.process_frame
		if page.visible or page.unit != null:
			stuck.append(how)
	check.call(stuck.is_empty(), "leaving_closes_page", str(stuck))
	bm.enter_battle(-1, true) # 上面绕过主场景直接退的，这里也直接进回来

	BattleUIVerify._setup_scene(main_node)
	_key(bm, KEY_TAB)
	var held := InputEventKey.new()
	held.keycode = KEY_TAB
	held.pressed = true
	held.echo = true
	bm.handle_input(held)
	check.call(page.visible, "holding_tab_keeps_page")
	page.select(bm.dummies[1])
	bm.dummies[1].is_alive = false
	await tree.process_frame
	await tree.process_frame
	check.call(page.unit == bm.hero, "fallen_unit_falls_back_to_hero")
	page.close()
	bm.active_unit = bm.dummies[1]
	bm.open_inspect()
	check.call(page.unit == bm.hero, "never_opens_the_dead")
	page.close()

	# ---------- 3. 开着时行动条不走，关上接着走
	bm.open_inspect(bm.hero)
	bm.set_simulation_frozen(false)
	bm.auto_mode = true
	bm.phase = BattleManager.Phase.PLAYER_TURN
	var cell := bm.hero.grid_cell
	for i in range(30):
		bm._process(0.05)
	check.call(bm.phase == BattleManager.Phase.PLAYER_TURN and bm.hero.grid_cell == cell, "auto_battle_waits_while_open")
	bm.auto_mode = false
	bm.phase = BattleManager.Phase.ATB_TICK
	for u in bm.all_units:
		u.atb = 0.0
	for i in range(8):
		await tree.process_frame
	var frozen := bm.all_units.all(func(u: BattleUnit) -> bool: return u.atb == 0.0)
	page.close()
	for i in range(8):
		await tree.process_frame
	check.call(frozen and bm.all_units.any(func(u: BattleUnit) -> bool: return u.atb > 0.0), "battle_waits_while_open")

	# ---------- 4. 数字和战斗里一致
	BattleUIVerify._setup_scene(main_node)
	bm.dummies[0].guard_turns = 0
	var moves := BattleInspectInfo.moves(bm.hero, bm)
	var wrong: Array[String] = []
	for i in range(6):
		var m := moves[i]
		if m.get("empty", false):
			continue
		var sk := bm.skills[i]
		var cost := bm.get_stamina_cost(i) if sk.has("stamina_cost") else bm.get_effective_skill_qi_cost(i)
		if int(m["cost"]) != cost or int(m["cd"]) != int(sk["cd"]):
			wrong.append("%s cost" % m["name"])
		if str(sk["target_mode"]) == "CARDINAL_DIR":
			var real := bm.compute_skill_aoe_cells(i, Vector2i(6, 5), Vector2i(1, 0), Vector2i(7, 5))
			if real.size() != (m["hit"] as Array).size():
				wrong.append("%s cells" % m["name"])
	check.call(moves.size() == 6 and wrong.is_empty(), "hero_moves_match_rules", str(wrong))
	var atk := bm.hero.atk
	Statuses.add(bm.hero, "slack", 2)
	var weak := int(BattleInspectInfo.moves(bm.hero, bm)[0]["attack"])
	check.call(weak < int(moves[0]["attack"]) and bm.hero.atk == atk, "statuses_change_shown_attack", "%d -> %d" % [moves[0]["attack"], weak])
	bm.hero.statuses.clear()

	# 攻击力、摧破、绵劲按规则重算一遍
	bm.set_encounter("wudang_spar_disciple")
	bm.use_prototype_hero_stats = false
	bm.enter_battle(-1, true)
	bm.set_simulation_frozen(true)
	var foe_u := bm.dummies[0]
	var off: Array[String] = []
	var fm := BattleInspectInfo.moves(foe_u, bm)
	for i in range(foe_u.enemy_skill_ids.size()):
		var esk := EnemyAI.get_skill(foe_u.enemy_skill_ids[i])
		if float(esk["mult"]) > 0.0 and (int(fm[i]["attack"]) != roundi(foe_u.atk * float(esk["mult"])) or int(fm[i]["break"]) != Ward.enemy_power(foe_u, esk)):
			off.append(str(esk["name"]))
	foe_u.mianjin = 2
	foe_u.mianjin_turns = 2
	var said_m := BattleInspectInfo.states(foe_u, bm.hero.atk).filter(func(s: Dictionary) -> bool: return s["name"] == "绵劲")[0]["desc"] as String
	var hp0 := foe_u.hp
	var cap0 := foe_u.max_qi
	bm._tick_ailments(foe_u, true)
	if not said_m.contains("真气上限少 %d，气血掉 %d" % [cap0 - foe_u.max_qi, hp0 - foe_u.hp]) or cap0 == foe_u.max_qi:
		off.append("mianjin: %s vs %d %d" % [said_m, cap0 - foe_u.max_qi, hp0 - foe_u.hp])
	check.call(off.is_empty(), "shown_numbers_match_battle", str(off))
	bm.use_prototype_hero_stats = true

	# ---------- 5. 每场遭遇的每个人都写得出来，字不出框；身上挂满状态也一样
	var bust: Array[String] = []
	var people := 0
	for enc: String in EnemyAI.load_data()["encounters"].keys() + [BattleManager.ENCOUNTER_TRAINING]:
		bm.set_encounter(enc)
		bm.enter_battle(-1, true)
		bm.set_simulation_frozen(true)
		var ends := BattleInspectInfo.win_lose(bm)
		if ends[0] == "" or ends[1] == "":
			bust.append(enc + " has no win/lose text")
		for full: bool in [false, true]:
			for u: BattleUnit in bm.all_units:
				if full:
					_load_up(u)
					if not u.rage.is_empty() and not u.raging:
						BeastMoves._go_mad(u, bm)
				page.open(bm, u)
				people += 1
				var said := _text(page)
				if not said.contains(u.unit_name):
					bust.append("%s: %s missing" % [enc, u.unit_id])
				for id: String in u.statuses:
					if not said.contains(str(Statuses.INFO[id]["name"])):
						bust.append("%s: %s lacks %s" % [enc, u.unit_id, id])
				for i in range(page.moves.size()):
					page._show_move(i)
					_check_fits(page, "%s/%s/%d" % [enc, u.unit_id, i], bust)
		page.close()
	check.call(bust.is_empty(), "everyone_reads_well", "%d pages %s" % [people, bust.slice(0, 6)])

	# 对手没有的东西不能编出来
	bm.set_encounter(BattleManager.ENCOUNTER_BANDITS)
	bm.enter_battle(-1, true)
	page.open(bm, bm.dummies[1])
	var foe := _text(page)
	check.call(not foe.contains("暴击") and not foe.contains("精力") and not foe.contains("兵器"), "enemy_page_invents_nothing")

	# ---------- 6. 打完自动收起
	bm._declare_victory("")
	check.call(not page.visible, "victory_closes_page")
	bm.open_inspect(bm.hero)
	check.call(not page.visible, "cannot_open_after_battle")
	check.call(hud.key_hints.visible, "hints_shown_when_idle")

	if failures.is_empty():
		print("[BATTLE_INSPECT_VERIFY_PASS] All %d battle inspect checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		push_error("[BATTLE_INSPECT_VERIFY_FAIL] " + str(failures))
		tree.quit(1)


static func _key(bm: BattleManager, key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	bm.handle_input(ev)


static func _wheel(bm: BattleManager, dir: MouseButton, times: int) -> void:
	for i in range(times):
		var ev := InputEventMouseButton.new()
		ev.button_index = dir
		ev.pressed = true
		bm.handle_input(ev)


## 能有的状态全挂上
static func _load_up(u: BattleUnit) -> void:
	for id: String in Statuses.ORDER:
		Statuses.add(u, id, 2)
	u.mianjin = 2
	u.mianjin_turns = 2
	u.pulse_locks = 1
	u.inner_wound = 10
	u.armor_shred_turns = 2
	u.armor_shred_pct = 0.1
	u.guard_turns = 2
	u.guard_front_dr = 0.35
	u.guard_atk_buff = 0.15
	u.next_hit_bonus = 0.25
	if u.front_art != "":
		u.qi_buff_turns = 2


static func _text(page: BattleInspectPage) -> String:
	var out := PackedStringArray()
	for l: Label in page.stage.find_children("*", "Label", true, false):
		out.append(l.text)
	return "\n".join(out)


static func _check_fits(page: BattleInspectPage, tag: String, bad: Array[String]) -> void:
	for l: Label in page.stage.find_children("*", "Label", true, false):
		if l.is_queued_for_deletion() or l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			continue
		if l.get_minimum_size().x > l.size.x + 0.5 or l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 0.5:
			bad.append("%s too wide: %s" % [tag, l.text])


## 实机截图，参数见 main.gd。<png> 写成 fps 就不存图，量 300 帧的帧率
static func capture(main_node: Node, spec: PackedStringArray) -> void:
	var tree := main_node.get_tree()
	main_node.set_process_unhandled_input(false) # 截图时别人在敲键盘，不能漏进来
	await tree.process_frame
	await tree.process_frame
	var bm: BattleManager = main_node.get("battle_manager")
	if spec[1] == "scene":
		BattleUIVerify._setup_scene(main_node)
		Statuses.add(bm.dummies[0], "burn", 2)
		Statuses.add(bm.dummies[0], "slack", 1)
	else:
		bm.set_encounter(spec[1])
		main_node.call("_enter_battle_immediate", true)
		bm.set_simulation_frozen(true)
	if spec[2].begins_with("tilt_"):
		bm.stage.cam_zoom_t = float(spec[3]) if spec.size() > 3 else 0.5
		bm.stage.tilt_camera(float(spec[2].substr(5)))
	elif spec[2] != "board":
		bm.open_inspect(bm.all_units[int(spec[2])])
		if spec.size() > 3:
			bm.hud.inspect_page._show_move(int(spec[3]))
	bm.stage.apply_camera(bm.camera, bm.water_system, 0.0, true, bm.dof_enabled)
	for i in range(40):
		await tree.process_frame
	if spec[0] == "fps":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		for i in range(60):
			await tree.process_frame
		var from := Time.get_ticks_usec()
		for i in range(300):
			await tree.process_frame
		print("[BATTLE_FPS] %s %s fps=%.0f" % [spec[1], spec[2], 300.0e6 / float(Time.get_ticks_usec() - from)])
		tree.quit(0)
		return
	main_node.call("_save_screenshot", spec[0])
	tree.quit(0)


## 从脚底到头顶在画面上占多少像素，乘上离镜头多远，免得把远近也算进去
static func _tall_on_screen(u: BattleUnit, bm: BattleManager) -> float:
	return bm.camera.unproject_position(u.position).distance_to(bm.camera.unproject_position(u.get_head_world_pos())) * bm.camera.position.distance_to(u.position)
