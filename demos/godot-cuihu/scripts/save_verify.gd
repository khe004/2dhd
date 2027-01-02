class_name SaveVerify
extends RefCounted

## 看板 #35 无头门禁：--verify-save
## 存档要能把整局带回来（角色、武学、门派、任务、所在地、已清遭遇），坏档不能伤到当前进度，
## 自动存档不能在战斗 / 对话里写，也不能把上一局的自动存档冲掉；菜单和其他面板互不打架。

const SAVE_DIR := "user://saves_verify"
const SID := "wudang"
const WD := "S05_wudang_mountain"
const T02 := "T02_heifeng_road_proto"
const BANDITS := "enc_bandit_heifeng_squad"
const QUEST := "q_bounty_heifeng_road"


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[SAVE_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[SAVE_FAIL] " + msg)
			failures.append(msg)

	var sv: SaveManager = main_node.get("save_manager")
	var pages: MenuPages = main_node.get("menu_pages")
	var menu := pages.system_page
	var gs: GameStateStore = main_node.get("game_state")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var sm: SectManager = main_node.get("sect_manager")
	var dir: SectStoryDirector = main_node.get("sect_story_director")
	var dq: DialogueQuestManager = main_node.get("dialogue_quest_manager")
	var router: WorldRouter = main_node.get("world_router")
	var atmo: AtmosphereSystem = main_node.get("atmosphere_system")
	var player: PlayerController = main_node.get("player")
	var hud: CuihuHUD = main_node.get("hud")

	# ---------- 1. 接入；门禁不碰玩家存档
	check.call(sv != null and not pages.is_open, "save_system_in_main_scene")
	check.call(sv.save_dir == SAVE_DIR and not sv.autosave_enabled, "gate_never_touches_player_saves", sv.save_dir)
	check.call(hud.icon_bar.buttons.has("system"), "hud_icon_bar_lists_system")
	_wipe()
	check.call(sv.latest_slot() == "" and not pages.open_on_launch(), "no_start_menu_without_saves")

	# ---------- 2. 造一局有进度的：清了劫匪、接了悬赏、拜入武当、剧情查案中、改了武学和昼夜
	gs.apply_origin("poor_scholar", "测试书生", "female", {"comprehension": 4})
	gs.receive_practice_sword() # 带着剑法的角色身上有剑，读档不用再补
	dq.accept_quest(QUEST, false)
	router.travel_to(T02, "from_east", true)
	dq.on_encounter_victory(BANDITS)
	gs.set_morality(35)
	gs.add_silver(77)
	gs.consume_attribute_pill("pill_agility")
	gs.record_daily_usage("verify_daily")
	gs.advance_day(3)
	gs.add_martial_points(500)
	router.travel_to(WD, "from_mountain_gate", true)
	sm.pass_trial(SID)
	sm.join_sect(SID)
	sm.grant_renown(SID, 60)
	sm.try_promote(SID)
	WudangSectVerify._old_hand(sm) # 纯阳功也练到四重
	gs.world_calendar.merge({"season_index": 3, "day": 35}, true) # 冬月。山上跟着年历走，冬天的存档读回来还是冬天
	sm.sync_day_to_calendar()
	sm.dispatch_dailies(SID)
	dir.start_arc(SID)
	dir.open_arena(SID, "attack")
	dir.find_clue(SID, "dregs")
	player.set_pose(Vector3(1.4, 0.04, 8.0), 1, 0)
	atmo.set_season(AtmosphereSystem.Season.WINTER, true)
	atmo.set_dusk(true, true)
	var before := _snapshot(sv)
	var pos_before := player.position
	check.call(sv.save_slot("slot_1") and FileAccess.file_exists(sv.slot_path("slot_1")), "manual_save_writes_file")
	check.call(not FileAccess.file_exists(sv.slot_path("slot_1") + ".tmp"), "no_temp_file_left")
	var d := sv.describe_slot("slot_1")
	check.call(d["character_name"] == "测试书生" and str(d["region_name"]) == "武当山·太极广场" and str(d["sect"]).contains("在籍弟子") and str(d["saved_text"]) != "", "slot_summary", str(d))

	# ---------- 3. 当作关掉重开：全部回到新档，再读回来，整份存档逐字段一致
	_new_game(gs, ms, sm, dir, dq, router)
	check.call(dq.get_quest_status(QUEST) == DialogueQuestManager.QuestStatus.NOT_STARTED and not sm.is_member(SID), "new_game_is_clean")
	check.call(sv.load_slot("slot_1", true) == "ok", "load_ok")
	var after := _snapshot(sv)
	check.call(after == before, "full_roundtrip_identical", "" if after == before else _diff(before, after))
	check.call(router.current_region_id == WD and player.position.distance_to(pos_before) < 0.01 and player.facing_row == 1, "back_at_same_spot", str(player.position))
	check.call(atmo.is_dusk and atmo.current_season == AtmosphereSystem.Season.WINTER and bool(main_node.get("is_dusk")), "season_and_dusk_restored")
	check.call(dq.get_quest_status(QUEST) == DialogueQuestManager.QuestStatus.READY_TURNIN, "quest_ready_to_turn_in", dq.get_quest_status_name(QUEST))
	check.call(sm.is_member(SID) and int(dir.get_story(SID)["arc_stage"]) == SectStoryDirector.ARC_ARENA and (dir.get_story(SID)["clues"] as Array).has("dregs"), "sect_and_story_restored")
	check.call(int(ms.learned_internal_ranks["art_wudang_chunyang"]) == 4, "martial_rank_restored", str(ms.learned_internal_ranks))
	# 改版前的旧存档：穴位全退，门派大事的经脉点当场补上；读进来没动过，不能去顶自动存档
	var path := sv.slot_path("slot_1")
	var raw_old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var grown: Dictionary = raw_old["martial_meridian"]
	grown.erase("growth_version")
	grown["bonus_meridian_points"] = 0
	grown.erase("meridian_levels")
	grown["meridian_unlocked_counts"] = {"ren": 3}
	var f := FileAccess.open(sv.slot_path("slot_3"), FileAccess.WRITE)
	f.store_string(JSON.stringify(raw_old))
	f.close()
	_new_game(gs, ms, sm, dir, dq, router)
	var loaded_old := sv.load_slot("slot_3", true)
	await main_node.get_tree().process_frame
	await main_node.get_tree().process_frame
	check.call(loaded_old == "ok" and ms.get_meridian_spent_points() == 0 and ms.bonus_meridian_points == int(ms.rules["story_points"]["inner"]) and not sv._dirty and not sv._touched, "old_save_gets_gifts_without_touching_autosave", "%s 赠点 %d 花掉 %d" % [loaded_old, ms.bonus_meridian_points, ms.get_meridian_spent_points()])
	var ink := main_node.get("menu_pages") as MenuPages
	check.call(ink.meridian_page.notice != "", "old_save_tells_the_player")
	sv.load_slot("slot_1", true)
	check.call(ink.meridian_page.notice == "", "notice_stays_out_of_other_saves")
	check.call(not player.controls_locked, "player_can_move_after_load")

	# ---------- 4. 清过的劫匪不会复活，读档后仍能交任务
	router.travel_to(T02, "from_east", true)
	check.call(router.is_encounter_cleared(BANDITS) and bool(router.active_region_script_ref.get("roadblock_cleared")), "cleared_roadblock_stays_cleared")
	sv.save_slot("slot_2")
	_new_game(gs, ms, sm, dir, dq, router)
	sv.load_slot("slot_2", true)
	check.call(bool(router.active_region_script_ref.get("roadblock_cleared")) and router.get_nearby_encounter(_encounter_pos(router)).is_empty(), "load_into_road_keeps_roadblock_open")
	check.call(dq.complete_quest(QUEST, false) and not dq.complete_quest(QUEST, false), "quest_can_be_turned_in_once")

	# ---------- 5. 每个能进的区域都能原地存读
	for rid in WorldRouter.PLAYABLE_REGIONS:
		router.travel_to(str(rid), "", true)
		var p0 := player.position
		sv.save_slot("slot_3")
		router.travel_to("T01_watertown_proto" if rid != "T01_watertown_proto" else WD, "", true)
		sv.load_slot("slot_3", true)
		check.call(router.current_region_id == str(rid) and player.position.distance_to(p0) < 0.01, "region_roundtrip_" + str(rid))
	# 武当山重做前的存档：老平台高 1.25 米，读到新地图里回出生点
	router.travel_to(WD, "", true)
	sv.save_slot("slot_3")
	var old: Dictionary = sv.read_slot("slot_3")["slot"].system_states["world"].duplicate(true)
	var wd_spawn := player.position
	var landed := true
	for op: Array in [[1.4, 1.25, 3.1], [-0.15, 0.65, 9.45], [0.0, 2.0, -7.25], [8.75, 1.25, 1.9]]:
		old["pos"] = op
		router.travel_to("T01_watertown_proto", "", true)
		router.restore_region(old)
		sv._apply_world(old)
		var gy := RegionWudangMountain.sample_walkable_height(Vector2(player.position.x, player.position.z))
		landed = landed and router.current_region_id == WD and (player.position.distance_to(wd_spawn) < 0.01 or absf(player.position.y - gy) < 0.5)
	check.call(landed, "old_wudang_save_lands_on_ground", str(player.position))
	# 山门、后院并进武当山之前的档：写成真的存档文件再读，落在新图里的同一处，去过的地方也跟着换
	for op: Array in [["S05_wudang_gate", RegionWudangGate.AT, Vector3(0.4, 0.09, 7.2), "from_road"], ["S05_wudang_back", RegionWudangBack.AT, Vector3(8.0, 2.6, -13.1), "from_road"]]:
		var o: Vector3 = op[2]
		var file := sv.build_slot("slot_3").to_dict()
		var fw: Dictionary = file["system_states"]["world"]
		fw["region_id"] = op[0]
		fw["spawn_id"] = op[3]
		fw["pos"] = [o.x, o.y, o.z]
		fw["visited_regions"] = ["T01_watertown_proto", "S05_wudang_gate", WD, "S05_wudang_back"]
		_write(sv.slot_path("slot_3"), JSON.stringify(file))
		var shown := str(sv.describe_slot("slot_3")["region_name"])
		router.travel_to("T01_watertown_proto", "", true)
		var res := sv.load_slot("slot_3", true)
		var seen: Array = router.visited_regions.keys()
		check.call(res == "ok" and shown == ("武当山·后院" if op[0] == "S05_wudang_back" else "武当山·山门") and router.current_region_id == WD and player.position.distance_to(o + op[1]) < 0.05 and seen.has(WD) and not seen.has(op[0]), "merged_map_save_" + String(op[0]), "%s %s %s" % [shown, player.position, seen])
		var want: Vector3 = RegionWudangBack.SHELTER_MIN + RegionWudangBack.AT if op[0] == "S05_wudang_back" else RegionWudangMountain.SHELTER_MIN
		# 存档的出生点在山门、人在后院：读完当帧，材质上的防雪范围和左上角地名都要跟着人
		var shelter: Vector3 = (main_node.get("atmosphere_system") as AtmosphereSystem).region_world_materials[0].get_shader_parameter("shelter_min")
		check.call(shelter.is_equal_approx(want) and router._shown_area == ("后院" if op[0] == "S05_wudang_back" else "山门"), "spot_synced_right_after_load_" + String(op[0]), "%s %s" % [shelter, router._shown_area])
	# 坐着喝茶时存：读回来站在凳子旁边
	router.travel_to("T01_watertown_proto", "default", true)
	player._sit_down(PlayerController.SEAT_SPOTS[0])
	var stand := player.safe_stand_pos
	sv.save_slot("slot_3")
	sv.load_slot("slot_3", true)
	check.call(player.state == PlayerController.State.IDLE and Vector2(player.position.x - stand.x, player.position.z - stand.z).length() < 0.01, "seated_save_loads_standing")

	# ---------- 6. 被追杀时读档不会凭空招来伏击
	router.travel_to(T02, "from_east", true)
	sv.load_slot("slot_1", true)
	sm.betray(SID, "renounce")
	dir.hunt_roll_override = 1.0
	router.travel_to(T02, "from_east", true)
	sv.save_slot("slot_3")
	dir.hunt_roll_override = 0.0
	sv.load_slot("slot_3")
	await _wait_curtain(tree, router)
	for _i in range(5):
		await tree.process_frame
	check.call(router.current_region_id == T02 and bool(sm.get_state(SID)["hunted"]) and not dq.is_dialogue_open and not player.controls_locked, "load_never_triggers_ambush")
	dir.hunt_roll_override = 1.0

	# ---------- 7. 坏档、新版本档、空档：拒读，当前进度一点不动
	var cur := _snapshot(sv)
	_write(sv.slot_path("slot_3"), "{ 写到一半")
	check.call(sv.load_slot("slot_3", true) == "corrupt", "truncated_file_rejected")
	_write(sv.slot_path("slot_3"), '{"schema_version": 1, "character_data": 5}')
	check.call(sv.load_slot("slot_3", true) == "corrupt", "wrong_shape_rejected")
	_write(sv.slot_path("slot_3"), '{"schema_version": 99, "character_data": {"character_name": "x"}}')
	check.call(sv.load_slot("slot_3", true) == "newer_version", "newer_version_rejected")
	# 字段类型不对也整份拒读（审查 S3）
	for bad in [["character_data", "silver", null], ["character_data", "silver", []], ["character_data", "free_attr_alloc", {"strength": null}],
			["world_calendar", "day", "五"], ["pill_tolerance", "counts", {"pill_agility": null}], ["martial_meridian", "presets", [{"slot_index": []}]],
			["martial_meridian", "learned_skill_ranks", {"x": {}}], ["martial_meridian", "sub_internal_ids", null]]:
		var bd := sv.build_slot("slot_3").to_dict()
		bd[bad[0]][bad[1]] = bad[2]
		_write(sv.slot_path("slot_3"), JSON.stringify(bd))
		check.call(sv.load_slot("slot_3", true) == "corrupt", "wrong_type_rejected_%s_%s" % [bad[1], str(bad[2])])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sv.slot_path("slot_3")))
	check.call(sv.load_slot("slot_3", true) == "empty", "empty_slot_rejected")
	check.call(_snapshot(sv) == cur, "failed_loads_change_nothing")
	# 地图改过：区域没了退回起点，位置站不了人就用出生点
	var odd := sv.build_slot("slot_3").to_dict()
	odd["system_states"]["world"]["region_id"] = "R99_gone"
	_write(sv.slot_path("slot_3"), JSON.stringify(odd))
	check.call(sv.load_slot("slot_3", true) == "ok" and router.current_region_id == "T01_watertown_proto" and player.is_walkable_at(player.position), "unknown_region_falls_back")
	odd["system_states"]["world"]["region_id"] = T02
	odd["system_states"]["world"]["pos"] = [900.0, 0.0, 900.0]
	_write(sv.slot_path("slot_3"), JSON.stringify(odd))
	check.call(sv.load_slot("slot_3", true) == "ok" and router.current_region_id == T02 and absf(player.position.x) < 50.0, "bad_position_uses_spawn", str(player.position))
	# 定名之前的旧存档叫「清风侠客」，读进来和存档列表里都换成现在的名字；自己起的名字不动
	var kept := sv.build_slot("slot_3").to_dict()
	var named := kept.duplicate(true)
	named["character_data"]["character_name"] = "清风侠客"
	_write(sv.slot_path("slot_3"), JSON.stringify(named))
	check.call(sv.describe_slot("slot_3")["character_name"] == "石小满" and sv.load_slot("slot_3", true) == "ok" and gs.character_name == "石小满", "old_default_name_becomes_new_name", gs.character_name)
	_write(sv.slot_path("slot_3"), JSON.stringify(kept))
	check.call(sv.load_slot("slot_3", true) == "ok" and gs.character_name == str(kept["character_data"]["character_name"]) and gs.character_name != "石小满", "own_name_is_kept", gs.character_name)
	# 没有任务和所在地的旧存档
	odd["system_states"] = {}
	_write(sv.slot_path("slot_3"), JSON.stringify(odd))
	check.call(sv.load_slot("slot_3", true) == "ok" and dq.get_quest_status(QUEST) == DialogueQuestManager.QuestStatus.NOT_STARTED, "old_save_without_new_fields_loads")

	# ---------- 8. 自动存档
	_wipe()
	sv.begin_new_run()
	sv.autosave_settle_sec = 0.05
	sv.autosave_enabled = true
	gs.add_silver(1)
	await tree.create_timer(0.3).timeout
	check.call(FileAccess.file_exists(sv.slot_path("auto")), "progress_triggers_autosave")
	var silver_a := gs.silver
	dq.open_dialogue_for_npc(dq.get_npc_ids_in_region(T02)[0] if not dq.get_npc_ids_in_region(T02).is_empty() else "")
	if not dq.is_dialogue_open:
		router.travel_to(WD, "from_mountain_gate", true)
		await tree.create_timer(0.3).timeout
		dq.open_dialogue_for_npc("npc_wudang_disciple")
	gs.add_silver(10)
	await tree.create_timer(0.3).timeout
	check.call(dq.is_dialogue_open and _file_silver(sv, "auto") == silver_a and not sv.save_slot("slot_1"), "no_save_during_dialogue")
	dq.close_dialogue()
	await tree.create_timer(0.3).timeout
	check.call(_file_silver(sv, "auto") == silver_a + 10, "autosave_catches_up_after_dialogue")
	main_node.call("request_sect_encounter", "wudang_hunt_squad", 1.0)
	for _i in range(240):
		if bool(main_node.get("in_battle_mode")) and not bool(main_node.call("is_battle_transition_locked")):
			break
		await tree.process_frame
	gs.add_silver(5)
	await tree.create_timer(0.3).timeout
	check.call(bool(main_node.get("in_battle_mode")) and _file_silver(sv, "auto") == silver_a + 10 and sv.load_slot("auto", true) == "busy", "no_save_or_load_in_battle")
	_press(main_node, KEY_ESCAPE)
	await tree.process_frame
	check.call(not pages.is_open, "menu_blocked_in_battle")
	# 战斗中关窗口：记的是进战斗前站的地方
	var explore_pos: Vector3 = main_node.get("_saved_explore_pos")
	sv.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var wpos: Array = sv.read_slot("auto")["slot"].system_states["world"]["pos"]
	check.call(_file_silver(sv, "auto") == silver_a + 15 and absf(float(wpos[0]) - explore_pos.x) < 0.01, "quit_in_battle_keeps_progress")
	main_node.call("_exit_battle_immediate")
	await tree.create_timer(0.3).timeout
	# 新开一局：第一次自动存档前把上一局挪走
	var old_silver := _file_silver(sv, "auto")
	# 连开两次新局、只进了趟城就关掉：旧进度原样还在（审查 M1）
	for _n in range(2):
		_new_game(gs, ms, sm, dir, dq, router)
		sv.begin_new_run()
		router.travel_to("C01_luoyang_city", "from_east_road", true)
		await tree.create_timer(0.3).timeout
		sv.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check.call(_file_silver(sv, "auto") == old_silver and _file_silver(sv, "auto_prev") == -1, "idle_new_games_never_replace_autosave")
	_new_game(gs, ms, sm, dir, dq, router)
	sv.begin_new_run()
	gs.add_silver(3)
	await tree.create_timer(0.3).timeout
	gs.add_silver(3)
	await tree.create_timer(0.3).timeout
	check.call(_file_silver(sv, "auto_prev") == old_silver and _file_silver(sv, "auto") == gs.silver and old_silver != gs.silver, "new_game_keeps_previous_autosave")
	var silver_run2 := gs.silver
	sv.begin_new_run()
	gs.add_silver(20)
	await tree.create_timer(0.3).timeout
	check.call(_file_silver(sv, "auto_prev") == silver_run2 and _file_silver(sv, "auto_prev2") == old_silver, "two_played_runs_keep_both_backups")
	# 自动存档坏了：不拿坏文件冲掉好备份（审查 S1）
	_write(sv.slot_path("auto"), "{ 坏的")
	sv.begin_new_run()
	gs.add_silver(1)
	await tree.create_timer(0.3).timeout
	check.call(_file_silver(sv, "auto_prev") == silver_run2 and _file_silver(sv, "auto") == gs.silver, "corrupt_autosave_never_overwrites_backup")
	# 写失败后会自己重试（审查 S2）：先把目录指到一个写不进去的地方
	_write(SAVE_DIR + "/blocker", "x")
	sv.save_dir = SAVE_DIR + "/blocker"
	gs.add_silver(1)
	await tree.create_timer(0.3).timeout
	var pending: bool = sv.get("_dirty")
	sv.save_dir = SAVE_DIR
	sv.set("_dirty_timer", 0.05)
	await tree.create_timer(0.3).timeout
	check.call(pending and _file_silver(sv, "auto") == gs.silver, "failed_autosave_retries")
	sv.autosave_enabled = false

	# ---------- 9. 菜单
	_press(main_node, KEY_ESCAPE)
	await tree.process_frame
	check.call(pages.current == "system" and menu.visible and player.controls_locked, "esc_opens_menu_and_locks_player")
	_press(main_node, KEY_B)
	_press(main_node, KEY_J)
	await tree.process_frame
	check.call(pages.current == "system" and not bool(main_node.call("is_battle_transition_locked")), "menu_swallows_other_keys")
	var vp := main_node.get_viewport().get_visible_rect()
	check.call(InkUIVerify._outside(menu.stage, vp) == "" and InkUIVerify._overflow(menu.stage) == "", "menu_fits_viewport", InkUIVerify._outside(menu.stage, vp) + InkUIVerify._overflow(menu.stage))
	(menu.save_btns["slot_1"] as Button).pressed.emit()
	check.call(_file_silver(sv, "slot_1") == gs.silver, "save_button_writes_empty_slot_at_once")
	gs.add_silver(50)
	# 用真实鼠标双击：同一帧连点，和隔 8 帧再点，都不能覆盖
	var btn_at := (menu.save_btns["slot_1"] as Button).get_global_rect().get_center()
	_click(main_node, btn_at)
	_click(main_node, btn_at)
	var clicked_ms := Time.get_ticks_msec()
	for _i in range(8):
		await tree.process_frame
	if Time.get_ticks_msec() - clicked_ms < InkPage.CONFIRM_QUIET_MS - 50: # 机器卡到这几帧就超过停手时间，那就不算双击了
		_click(main_node, btn_at)
	check.call(menu.armed == "save:slot_1" and _file_silver(sv, "slot_1") == gs.silver - 50, "double_click_never_overwrites", "%s %s" % [menu.armed, _file_silver(sv, "slot_1")])
	menu.sound_btn.pressed.emit()
	menu.sound_btn.pressed.emit()
	check.call(menu.armed == "" and menu.message == "" and (menu.save_btns["slot_1"] as Button).text == "存", "sound_button_drops_first_click")
	await tree.process_frame
	_click(main_node, btn_at)
	await _confirm_pause(tree)
	_click(main_node, btn_at)
	check.call(_file_silver(sv, "slot_1") == gs.silver, "mouse_overwrites_after_a_pause")
	gs.add_silver(50)
	(menu.save_btns["slot_1"] as Button).pressed.emit()
	check.call(_file_silver(sv, "slot_1") == gs.silver - 50, "overwrite_needs_second_click")
	await _confirm_pause(tree)
	(menu.save_btns["slot_1"] as Button).pressed.emit()
	check.call(_file_silver(sv, "slot_1") == gs.silver, "second_click_overwrites")
	check.call(not menu.load_btns.has("slot_2") and not (menu.load_btns["slot_1"] as Button).disabled, "empty_slot_cannot_be_loaded")
	var saved_silver := gs.silver
	gs.add_silver(500)
	(menu.load_btns["slot_1"] as Button).pressed.emit()
	check.call(pages.is_open and gs.silver == saved_silver + 500, "load_needs_second_click")
	(menu.load_btns["slot_1"] as Button).pressed.emit()
	check.call(pages.is_open and gs.silver == saved_silver + 500, "double_click_never_loads")
	await _confirm_pause(tree)
	(menu.load_btns["slot_1"] as Button).pressed.emit()
	await _wait_curtain(tree, router)
	check.call(not pages.is_open and gs.silver == saved_silver and not player.controls_locked, "load_button_restores_and_unlocks")
	_press(main_node, KEY_ESCAPE)
	await tree.process_frame
	menu.press_save("slot_1")
	pages.toggle("character")
	pages.toggle("system")
	await _confirm_pause(tree)
	menu.press_save("slot_1")
	check.call(menu.armed == "save:slot_1", "leaving_page_forgets_first_click", menu.armed)
	# 坏档、新版本档的说明要折在卡片里；自动存档写完，挂轴当场跟着变
	var future_file := sv.build_slot("slot_3").to_dict()
	future_file["schema_version"] = SaveSlotData.CURRENT_SCHEMA_VERSION + 1
	_write(sv.slot_path("slot_3"), JSON.stringify(future_file))
	menu.rebuild()
	var note_lbl: Label = null
	for l: Label in menu.stage.find_children("*", "Label", true, false):
		if l.text == SystemPage.REASON_TEXT["newer_version"]:
			note_lbl = l
	check.call(note_lbl != null and note_lbl.size.x <= 280.0 * InkUI.U + 1.0 and note_lbl.get_line_count() >= 2, "newer_version_note_wraps_in_card", str(note_lbl.size) if note_lbl != null else "没有这行字")
	router.travel_to("T01_watertown_proto", "", true)
	pages.open("system")
	sv.autosave()
	await tree.process_frame
	await tree.process_frame
	check.call(InkUIVerify._text(menu.stage).contains("翠\n湖") and pages.current == "system", "autosave_refreshes_open_page")
	menu.press_load("auto")
	var was_armed := menu.armed
	gs.add_silver(1)
	sv.autosave()
	await tree.process_frame
	await tree.process_frame
	check.call(was_armed == "load:auto" and menu.armed == "" and menu.message == "" and (menu.load_btns["auto"] as Button).text == "读", "autosave_cancels_pending_load", menu.armed)
	# 坐标坏了的档照样列出来，也不拖累别的档
	for junk: Variant in [null, {}, "x"]:
		var broken := sv.build_slot("slot_3").to_dict()
		broken["system_states"]["world"]["pos"] = [junk, 0, 0]
		_write(sv.slot_path("slot_3"), JSON.stringify(broken))
		menu.rebuild()
		check.call(str(sv.describe_slot("slot_3")["region_name"]).begins_with("翠湖驿站") and menu.load_btns.has("slot_3") and sv.latest_slot() != "", "broken_position_still_listed_%s" % type_string(typeof(junk)), str(sv.describe_slot("slot_3")))
	menu.old_btn.pressed.emit()
	check.call(menu.load_btns.keys() == SystemPage.OLD_SLOTS and menu.save_btns.is_empty(), "older_autosaves_can_only_be_loaded", str(menu.load_btns.keys()))
	_press(main_node, KEY_ESCAPE)
	await tree.process_frame
	check.call(not pages.is_open and not player.controls_locked, "esc_closes_menu")

	# ---------- 10. 启动时接着上次玩
	check.call(pages.open_on_launch() and menu.start_mode and menu.continue_btn != null and menu.save_btns.is_empty() and not pages.icon_bar.visible, "start_menu_offers_continue")
	_press(main_node, KEY_ENTER)
	await _wait_curtain(tree, router)
	check.call(not pages.is_open and not player.controls_locked, "enter_continues_last_save")
	var chose := [0]
	pages.new_game_chosen.connect(func() -> void: chose[0] += 1)
	pages.open_on_launch()
	_press(main_node, KEY_P)
	check.call(pages.current == "system", "start_menu_has_no_other_pages")
	_press(main_node, KEY_ESCAPE)
	await tree.process_frame
	check.call(chose[0] == 1 and not player.controls_locked, "start_menu_new_game_signals_once")

	# ---------- 11. 地图重做后，读档不会嵌进碰撞体
	# 每张武当地图逐点核对：存档肯放人的位置，物理上都没有嵌进栏杆、柱子（用引擎自己的碰撞查询对照）
	for rid: String in WorldRouter.PLAYABLE_REGIONS:
		if not rid.begins_with("S05"):
			continue
		router.travel_to(rid, "", true)
		await tree.physics_frame
		await tree.physics_frame
		var probe := CapsuleShape3D.new()
		var hull := player.get_node("CollisionShape3D") as CollisionShape3D
		probe.radius = (hull.shape as CapsuleShape3D).radius - 0.08
		probe.height = (hull.shape as CapsuleShape3D).height - 0.16
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = probe
		query.collision_mask = CollisionBuilder.LAYER_LOWER
		for b in tree.get_nodes_in_group(SolidPerson.GROUP): # 人和主角叠着时不挡路，走得开，不算嵌住
			query.exclude += [(b as StaticBody3D).get_rid()]
		var space := player.get_world_3d().direct_space_state
		var stood := 0
		var refused := 0
		var stuck: Array[String] = []
		# 整张武当山从山路口到悬崖静室都要扫到，格子放粗一点；室内照旧
		var box := Rect2i(-42, -64, 160, 190) if rid == WD else (Rect2i(-72, -60, 156, 96) if rid == "S05_wudang_wild" else Rect2i(-80, -60, 161, 141))
		var step := 0.5 if rid in [WD, "S05_wudang_wild"] else 0.25
		var reach := Rect2(Vector2.ZERO, Vector2.ZERO)
		for ix in range(box.position.x, box.end.x):
			for iz in range(box.position.y, box.end.y):
				var at := Vector3(ix * step, 0.0, iz * step)
				at.y = float(player.walkable_height_provider.call(Vector2(at.x, at.z)))
				if at.y < -900.0:
					continue
				if not sv.can_stand_at(at):
					refused += 1
					continue
				stood += 1
				reach = reach.expand(Vector2(at.x, at.z))
				query.transform = Transform3D(Basis.IDENTITY, at + hull.position)
				if not space.intersect_shape(query, 1).is_empty():
					stuck.append(str(at))
		check.call(stood > 500 and refused > 20 and stuck.is_empty(), "loaded_pos_never_inside_colliders_" + rid, "stood=%d refused=%d stuck=%d %s" % [stood, refused, stuck.size(), stuck.slice(0, 5)])
		if rid == WD:
			check.call(reach.encloses(Rect2(-18.0, -28.5, 74.0, 87.0)), "collider_scan_covers_whole_mountain", str(reach))

	_wipe()
	_new_game(gs, ms, sm, dir, dq, router)
	var total := int(stats["passed"]) + failures.size()
	if failures.is_empty():
		print("[SAVE_VERIFY_PASS] All %d save checks passed!" % total)
		tree.quit(0)
	else:
		print("[SAVE_VERIFY_FAIL] %d/%d failed: %s" % [failures.size(), total, str(failures)])
		tree.quit(1)


# ------------------------------------------------------------------ 实机截图（--capture-save-menu=<png>,<menu|start>）

static func setup_capture(main_node: Node3D, scene: String) -> void:
	var sv: SaveManager = main_node.get("save_manager")
	var router: WorldRouter = main_node.get("world_router")
	var sm: SectManager = main_node.get("sect_manager")
	var gs: GameStateStore = main_node.get("game_state")
	_wipe()
	router.travel_to("C01_luoyang_city", "plaza", true)
	sv.save_slot("slot_1")
	gs.advance_day(4)
	gs.set_morality(15)
	router.travel_to(WD, "from_mountain_gate", true)
	sm.pass_trial(SID)
	sm.join_sect(SID)
	sv.save_slot("slot_2")
	sv.autosave()
	var pages: MenuPages = main_node.get("menu_pages")
	if scene == "start":
		pages.open_on_launch()
	else:
		pages.open("system")


# ------------------------------------------------------------------ 工具

## 一局的完整内容，走一遍 JSON 抹平整数 / 浮点差别，去掉存档时间
static func _snapshot(sv: SaveManager) -> Dictionary:
	var d := sv.build_slot("snap").to_dict()
	d.erase("saved_at_iso")
	# 去过的区域和已清遭遇是集合，顺序不算
	var w: Dictionary = d["system_states"]["world"]
	(w["visited_regions"] as Array).sort()
	(w["cleared_encounters"] as Array).sort()
	return JSON.parse_string(JSON.stringify(d))


static func _diff(a: Variant, b: Variant, path: String = "") -> String:
	if a is Dictionary and b is Dictionary:
		var out := ""
		for k in a.keys():
			if not b.has(k):
				out += "%s/%s 丢了; " % [path, k]
			elif a[k] != b[k]:
				out += _diff(a[k], b[k], "%s/%s" % [path, k])
		for k in b.keys():
			if not a.has(k):
				out += "%s/%s 多了; " % [path, k]
		return out
	return "%s: %s -> %s; " % [path, str(a), str(b)]


static func _new_game(gs: GameStateStore, ms: MartialMeridianSystem, sm: SectManager, dir: SectStoryDirector,
		dq: DialogueQuestManager, router: WorldRouter) -> void:
	gs.reset_to_new_game()
	ms.reset_to_showcase_state(false)
	sm.reset_states()
	dir.reset_story()
	dq.import_state({})
	router.visited_regions.clear()
	router.cleared_encounters.clear()
	router.travel_to("T01_watertown_proto", "default", true)


static func _encounter_pos(router: WorldRouter) -> Vector3:
	var p: Array = router.active_encounters[0]["pos"]
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


static func _file_silver(sv: SaveManager, slot_id: String) -> int:
	var res := sv.read_slot(slot_id)
	return int((res["slot"] as SaveSlotData).character_data["silver"]) if bool(res["ok"]) else -1


static func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


static func _wipe() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR))
	for f in DirAccess.get_files_at(SAVE_DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_DIR + "/" + f))


static func _wait_curtain(tree: SceneTree, router: WorldRouter) -> void:
	for _i in range(300):
		await tree.process_frame
		if not router.is_transition_busy():
			return


## 等够确认按钮的停手时间。按真实时钟等：机器忙时一帧很长，SceneTreeTimer 会提前到点
static func _confirm_pause(tree: SceneTree) -> void:
	var until := Time.get_ticks_msec() + InkPage.CONFIRM_QUIET_MS + 20
	while Time.get_ticks_msec() < until:
		await tree.process_frame


static func _click(main_node: Node, at: Vector2) -> void:
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		main_node.get_viewport().push_input(ev, true)


static func _press(main_node: Node, key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = true
	main_node.get_viewport().push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	main_node.get_viewport().push_input(up)
