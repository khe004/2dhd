class_name SectPanelVerify
extends RefCounted

## 看板 #25 无头门禁：--verify-sect-panel
## 门派面板（G 键）在各种门派状态下显示对、随状态实时刷新、和对话 / 成长面板互不打架、不超出 1280×720。

const SID := "wudang"
const REGION := "S05_wudang_mountain"
const GATE := "npc_wudang_disciple"


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[SPANEL_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[SPANEL_FAIL] " + msg)
			failures.append(msg)

	var panel: SectPanelUI = main_node.get("sect_panel_ui")
	var sm: SectManager = main_node.get("sect_manager")
	var dir: SectStoryDirector = main_node.get("sect_story_director")
	var dq: DialogueQuestManager = main_node.get("dialogue_quest_manager")
	var router: WorldRouter = main_node.get("world_router")
	var gs: GameStateStore = main_node.get("game_state")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var growth: GrowthPanelUI = main_node.get("growth_panel_ui")
	var player: PlayerController = main_node.get("player")
	var hud: CuihuHUD = main_node.get("hud")

	# ---------- 1. 接入
	check.call(panel != null and panel.is_inside_tree() and not panel.is_open, "panel_in_main_scene_closed_by_default")
	check.call(hud.status_label.text.contains("G 门派") and hud.status_label.text.contains("P 经脉"), "hud_hint_lists_g_key", hud.status_label.text)
	var src := FileAccess.get_file_as_string("res://scripts/sect_panel_ui.gd")
	check.call(not src.contains('"%s"' % SID) and not src.contains("武当"), "panel_has_no_hardcoded_sect")

	router.travel_to(REGION, "from_mountain_gate", true)
	for _i in range(4):
		await tree.process_frame
	_fresh(gs, sm, dir, ms)

	# ---------- 2. 散人：G 打开、列出可拜之门；Esc 关闭；开着时锁住角色
	_press(main_node, KEY_G)
	await tree.process_frame
	check.call(panel.is_open and panel.overlay_bg.visible and player.controls_locked, "g_opens_panel_and_locks_player")
	check.call(panel.title_lbl.text.contains("散人") and _t(panel.identity_text).contains("武当派") and _t(panel.identity_text).contains("可入山"), "unaffiliated_lists_joinable_sects", _t(panel.identity_text))
	_press(main_node, KEY_P)
	await tree.process_frame
	check.call(panel.is_open and not growth.is_open, "panel_swallows_p_key")
	_press(main_node, KEY_ESCAPE)
	await tree.process_frame
	check.call(not panel.is_open and not player.controls_locked, "esc_closes_and_unlocks")

	growth.set_panel_visible(true)
	_press(main_node, KEY_G)
	await tree.process_frame
	check.call(growth.is_open and not panel.is_open, "g_ignored_while_growth_panel_open")
	growth.set_panel_visible(false)
	dq.open_dialogue_for_npc(GATE)
	panel.set_panel_visible(true)
	check.call(dq.is_dialogue_open and not panel.is_open, "panel_blocked_during_dialogue")
	dq.close_dialogue()

	# ---------- 3. 在籍：身份、师父、门忠、支持度、晋升条件
	gs.set_morality(15)
	sm.pass_trial(SID)
	sm.join_sect(SID)
	panel.set_panel_visible(true)
	var idt := _t(panel.identity_text)
	check.call(panel.title_lbl.text.contains("武当派") and panel.status_lbl.text == "在籍弟子" and idt.contains("外门弟子") and idt.contains("清虚"), "member_identity_and_master", idt)
	check.call(int(panel.loyalty_bar.value) == sm.get_loyalty(SID) and int(panel.support_bar.value) == sm.get_support(SID) and panel.support_lbl.text.contains("外门"), "bars_match_loyalty_and_support", panel.support_lbl.text)
	check.call(idt.contains("内门弟子") and idt.contains("✗"), "next_rank_requirements_shown")
	var tiers := _t(panel.tiers_text)
	check.call(tiers.contains("外门　已达") and tiers.contains("还差") and tiers.contains("宗师真传（气运所限）"), "support_tier_ladder_respects_fortune_cap", tiers)
	check.call(panel.support_lbl.text.contains("/ 100") and panel.support_lbl.text.contains("气运上限 80") and panel.support_cap_mark.visible and is_equal_approx(panel.support_cap_mark.anchor_left, 0.8) and tiers.contains("上限升到 100"), "support_cap_hint_and_mark", panel.support_lbl.text)

	# ---------- 4. 差事与特权（面板开着时随信号刷新）
	var today := sm.dispatch_dailies(SID)
	var dut := _t(panel.duties_text)
	var labels_ok := not today.is_empty()
	for did in today:
		labels_ok = labels_ok and dut.contains(sm.get_sect(SID).get_daily(did).label)
	check.call(labels_ok and dut.contains("待办"), "dispatched_dailies_listed_live", dut)
	sm.complete_daily(SID, today[0])
	check.call(_t(panel.duties_text).contains("已毕"), "completed_daily_marked_live")
	dut = _t(panel.duties_text)
	check.call(dut.contains("丹房研习") and dut.contains("可用") and dut.contains("长老传功") and dut.contains("需支持度 60"), "privileges_show_label_and_threshold", dut)

	# ---------- 5. 门规：犯规计次、停特权、思过
	sm.report_deed("bully_weak")
	var rl := _t(panel.rules_text)
	check.call(rl.contains("禁恃强凌弱") and rl.contains("已犯 1 次") and rl.contains("满 3 次逐出"), "rule_offense_count_shown", rl)
	check.call(rl.contains("悬崖静室思过") and rl.contains("还剩 2 日"), "confinement_countdown_shown")
	dut = _t(panel.duties_text)
	check.call(dut.contains("思过期间") and dut.contains("停用至第"), "confined_hides_dailies_and_shows_suspension", dut)
	panel.set_panel_visible(false)
	gs.advance_day(2)

	# ---------- 6. 门派大事：可开启 → 查案 → 擂台 → 落定；出师条件
	sm.add_loyalty(SID, 40)
	sm.grant_support(SID, 60 - sm.get_support(SID))
	sm.try_promote(SID)
	panel.set_panel_visible(true)
	check.call(_t(panel.arc_text).contains("可开启"), "arc_ready_hint", _t(panel.arc_text))
	check.call(_t(panel.arc_text).contains("✗大事落定"), "graduation_conditions_listed")
	dir.start_arc(SID, "fight")
	check.call(_t(panel.arc_text).contains("查案中 · 线索 1 / 3"), "arc_investigation_progress_live", _t(panel.arc_text))
	dir.find_clue(SID, "dregs")
	dir.accuse(SID, "pilgrim")
	dir.resolve_bribe(SID, false)
	dir.record_bout(SID, true)
	check.call(_t(panel.arc_text).contains("已打 1 / 3 场，胜 1"), "arena_progress_live", _t(panel.arc_text))
	for _d in range(2):
		gs.advance_day(1)
		dir.record_bout(SID, true)
	check.call(_t(panel.arc_text).contains("已落定 · 昌盛") and _t(panel.identity_text).contains("昌盛"), "arc_resolved_prosper_shown", _t(panel.arc_text))

	# ---------- 7. 出师 / 叛门
	sm.add_loyalty(SID, 50 - sm.get_loyalty(SID))
	sm.try_promote(SID)
	sm.graduate(SID, true)
	panel.refresh_ui()
	check.call(panel.status_lbl.text == "已出师" and _t(panel.arc_text).contains("特权照旧保留") and _t(panel.identity_text).contains("出师弟子"), "graduated_view")
	panel.set_panel_visible(false)
	_fresh(gs, sm, dir, ms)
	gs.set_morality(15)
	sm.pass_trial(SID)
	sm.join_sect(SID)
	sm.betray(SID, "renounce")
	panel.set_panel_visible(true)
	check.call(panel.status_lbl.text == "叛出师门" and _t(panel.identity_text).contains("追杀"), "betrayed_hunted_view", _t(panel.identity_text))
	check.call(_t(panel.duties_text).contains("已失资格") and not _t(panel.duties_text).contains("需支持度"), "betrayed_privileges_forfeited", _t(panel.duties_text))

	# ---------- 8. 版面：不超出画面，内容不把面板撑大
	await tree.process_frame
	var vp := main_node.get_viewport().get_visible_rect()
	var pr := panel.main_panel.get_global_rect()
	check.call(vp.encloses(pr) and pr.size.y <= 560.0, "panel_fits_viewport", "panel=%s vp=%s" % [str(pr), str(vp)])
	panel.set_panel_visible(false)

	# ---------- 9. 和对话 / 战斗互锁（审查 M3）
	panel.set_panel_visible(true)
	dq.open_dialogue_for_npc(GATE)
	await tree.process_frame
	check.call(dq.is_dialogue_open and not panel.is_open and player.controls_locked, "dialogue_popping_up_closes_panel_keeps_player_locked")
	dq.close_dialogue()
	panel.set_panel_visible(true)
	var bm: BattleManager = main_node.get("battle_manager")
	main_node.call("request_sect_encounter", "wudang_hunt_squad", 1.0)
	await tree.process_frame
	check.call(main_node.get("in_battle_mode") and not panel.is_open, "entering_battle_closes_panel")
	_press(main_node, KEY_G)
	await tree.process_frame
	panel.set_panel_visible(true)
	check.call(not panel.is_open, "panel_blocked_in_battle")
	main_node.call("_exit_battle_immediate")
	await tree.process_frame
	# 审查 M3 残余：切图墨幕中按 G 打不开面板，墨幕散后人能动
	router.travel_to("C01_luoyang_city", "from_east_road", false)
	await tree.process_frame
	_press(main_node, KEY_G)
	await tree.process_frame
	var opened_mid := panel.is_open
	for _i in range(240):
		if not router.is_transition_busy():
			break
		await tree.process_frame
	check.call(not opened_mid and not panel.is_open and not player.controls_locked, "panel_blocked_during_travel_curtain", "opened_mid=%s" % opened_mid)

	_fresh(gs, sm, dir, ms)
	var total := int(stats["passed"]) + failures.size()
	if failures.is_empty():
		print("[SPANEL_VERIFY_PASS] All %d sect panel checks passed!" % total)
		tree.quit(0)
	else:
		print("[SPANEL_VERIFY_FAIL] %d/%d failed: %s" % [failures.size(), total, str(failures)])
		tree.quit(1)


# ------------------------------------------------------------------ 实机截图（--capture-sect-panel=<png>,<none|member|confined|graduated|hunted|capped>）

static func setup_capture(main_node: Node3D, scene: String) -> void:
	var panel: SectPanelUI = main_node.get("sect_panel_ui")
	var sm: SectManager = main_node.get("sect_manager")
	var dir: SectStoryDirector = main_node.get("sect_story_director")
	var gs: GameStateStore = main_node.get("game_state")
	var router: WorldRouter = main_node.get("world_router")
	router.travel_to(REGION, "from_mountain_gate", true)
	_fresh(gs, sm, dir, main_node.get("martial_meridian_system"))
	if scene != "none":
		gs.set_morality(15)
		sm.pass_trial(SID)
		sm.join_sect(SID)
		sm.add_loyalty(SID, 25)
		sm.grant_support(SID, 22)
		sm.try_promote(SID)
		var today := sm.dispatch_dailies(SID)
		if not today.is_empty():
			sm.complete_daily(SID, today[0])
	match scene:
		"confined":
			sm.report_deed("bully_weak")
		"graduated":
			sm.add_loyalty(SID, 60)
			sm.grant_support(SID, 60)
			sm.try_promote(SID)
			sm.start_arc(SID)
			sm.resolve_arc(SID, SectManager.FORTUNE_PROSPER)
			sm.try_promote(SID)
			sm.graduate(SID, true)
		"capped":
			sm.grant_support(SID, 100)
		"hunted":
			sm.betray(SID, "renounce")
		"member":
			sm.add_loyalty(SID, 10)
			sm.grant_support(SID, 20)
			sm.try_promote(SID)
			dir.start_arc(SID, "fight")
	panel.set_panel_visible(true)


static func _fresh(gs: GameStateStore, sm: SectManager, dir: SectStoryDirector, ms: MartialMeridianSystem) -> void:
	sm.reset_states()
	dir.reset_story()
	gs.set_morality(0)
	gs.stamina = gs.max_stamina
	if ms != null:
		ms.reset_to_starter_state(false)


static func _t(r: RichTextLabel) -> String:
	return r.get_parsed_text()


static func _press(main_node: Node, key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = true
	main_node.get_viewport().push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	main_node.get_viewport().push_input(up)
