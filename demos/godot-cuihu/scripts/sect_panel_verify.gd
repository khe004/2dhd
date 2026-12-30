class_name SectPanelVerify
extends RefCounted

## 看板 #25 无头门禁：--verify-sect-panel
## 门派页（G 键，#82 起是全屏水墨页）在各种门派状态下显示对、随状态实时刷新、和对话 / 战斗互不打架、字不出框。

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

	var pages: MenuPages = main_node.get("menu_pages")
	var panel := pages.sect_page
	var sm: SectManager = main_node.get("sect_manager")
	var dir: SectStoryDirector = main_node.get("sect_story_director")
	var dq: DialogueQuestManager = main_node.get("dialogue_quest_manager")
	var router: WorldRouter = main_node.get("world_router")
	var gs: GameStateStore = main_node.get("game_state")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var player: PlayerController = main_node.get("player")
	var hud: CuihuHUD = main_node.get("hud")

	# ---------- 1. 接入
	check.call(panel.is_inside_tree() and not pages.is_open, "page_in_main_scene_closed_by_default")
	check.call(hud.icon_bar.buttons.has("sect"), "hud_icon_bar_lists_sect")
	var src := FileAccess.get_file_as_string("res://scripts/sect_page.gd")
	check.call(not src.contains('"%s"' % SID) and not src.contains("武当"), "page_has_no_hardcoded_sect")

	router.travel_to(REGION, "from_mountain_gate", true)
	for _i in range(4):
		await tree.process_frame
	_fresh(gs, sm, dir, ms)

	# ---------- 2. 散人：G 打开、列出可拜之门；Esc 关闭；开着时锁住角色
	_press(main_node, KEY_G)
	var t := await _read(tree, panel)
	check.call(pages.current == "sect" and panel.visible and player.controls_locked, "g_opens_page_and_locks_player")
	check.call(panel.shown_sect_id == "" and t.contains("武当派") and t.contains("可入山") and t.contains("怎么拜师"), "unaffiliated_lists_joinable_sects", t)
	check.call(_fits(panel), "none_fits", InkUIVerify._overflow(panel.stage))
	# 还没做内容的门派（唐门）：身在其中也不能报错
	var bare := sm.sect_order.filter(func(id: String) -> bool: return not dir.content.has(id))
	check.call(not bare.is_empty() and bare.all(func(id: String) -> bool: return dir.daily_place(id, "any") == "" and dir._arena_cfg(id).is_empty()), "sect_without_content_is_safe", str(bare))
	_press(main_node, KEY_J)
	await tree.process_frame
	check.call(pages.current == "sect" and player.state != PlayerController.State.SKILL_SLASH, "page_swallows_other_keys")
	_press(main_node, KEY_ESCAPE)
	await tree.process_frame
	check.call(not pages.is_open and not player.controls_locked, "esc_closes_and_unlocks")
	gs.set_morality(-80)
	pages.open("sect")
	t = await _read(tree, panel)
	check.call(not t.contains("\n可入山\n") and _fits(panel), "barred_sect_says_why", t)
	pages.close()
	dq.open_dialogue_for_npc(GATE)
	pages.open("sect")
	check.call(dq.is_dialogue_open and not pages.is_open, "page_blocked_during_dialogue")
	dq.close_dialogue()

	# ---------- 3. 在籍：身份、师父、声望、晋升条件
	gs.set_morality(15)
	sm.pass_trial(SID)
	sm.join_sect(SID)
	pages.open("sect")
	t = await _read(tree, panel)
	check.call(t.contains("外门弟子") and t.contains("清虚"), "member_identity_and_master", t)
	check.call(panel.next_text(SID) == "再攒 20 点升内门" and t.contains("再攒 20 点升内门"), "next_rank_gap_shown", panel.next_text(SID))
	check.call(t.contains("领内门月例") and t.contains("气运昌盛才能到"), "renown_tier_ladder_respects_fortune_cap", t)
	var man := panel.stage.find_child("Runner", true, false) as Control
	check.call(man != null and man.get_rect().has_point(panel.runner_at(sm.get_renown(SID)) * InkUI.U + Vector2(0, -20)), "runner_stands_at_renown")
	var climbs := true
	for i in range(1, 101):
		climbs = climbs and panel.runner_at(i).y < panel.runner_at(i - 1).y
	for tier: Dictionary in sm.renown_tiers:
		climbs = climbs and panel.runner_at(int(tier["pct"])).is_equal_approx(panel._peak(sm.renown_tiers.find(tier)))
	check.call(climbs, "runner_climbs_with_every_point")

	# ---------- 4. 差事与特权（开着时随信号刷新）
	check.call(t.contains("去找执法弟子领这个月的差事"), "undispatched_day_says_where_to_go")
	var today := sm.dispatch_dailies(SID)
	t = await _read(tree, panel)
	var labels_ok := not today.is_empty()
	for did in today:
		labels_ok = labels_ok and t.contains(sm.get_sect(SID).get_daily(did).label) and t.contains("去" + dir.daily_place(SID, did))
	check.call(labels_ok, "dispatched_dailies_listed_live", t)
	sm.complete_daily(SID, today[0])
	t = await _read(tree, panel)
	check.call(t.contains("已办完"), "completed_daily_marked_live")
	check.call(t.contains("丹房研习") and t.contains("可用") and t.contains("长老传功") and t.contains("声望 60"), "privileges_show_label_and_threshold", t)
	check.call(_fits(panel), "member_fits", InkUIVerify._overflow(panel.stage))

	# ---------- 5. 门规：犯规计次、停特权、思过
	sm.report_deed("bully_weak")
	t = await _read(tree, panel)
	check.call(t.contains("禁恃强凌弱") and t.contains("已犯 1 次，满 3 次逐出"), "rule_offense_count_shown", t)
	check.call(t.contains("正在悬崖静室思过，还剩一个月") and t.contains("还停两个月") and not t.contains("去找执法弟子领"), "confined_hides_dailies_and_shows_suspension")
	check.call(_fits(panel), "confined_fits", InkUIVerify._overflow(panel.stage))
	pages.close()
	gs.advance_day(30)

	# ---------- 6. 门派大事：可开启 → 查案 → 擂台 → 落定；出师条件
	sm.grant_renown(SID, 60 - sm.get_renown(SID))
	sm.try_promote(SID)
	pages.open("sect")
	t = await _read(tree, panel)
	check.call(t.contains("入门满七个月才办") and t.contains("武当纯阳功练到四重"), "arc_and_graduation_say_how_long", t)
	pages.close()
	WudangSectVerify._old_hand(sm)
	pages.open("sect")
	t = await _read(tree, panel)
	check.call(t.contains("可以开启"), "arc_ready_hint", t)
	check.call(t.contains("办完门派大事") and t.contains("声望到 %d" % sm.get_sect(SID).graduation_min_renown), "graduation_conditions_listed")
	dir.start_arc(SID)
	t = await _read(tree, panel)
	check.call(t.contains("已经登册"), "arc_signed_up_live", t)
	dir.open_arena(SID, "yield")
	dir.record_bout(SID, true)
	t = await _read(tree, panel)
	check.call(t.contains("擂台已打 1 / 3 场，胜 1 场"), "arena_progress_live", t)
	for _i in range(2):
		dir.record_bout(SID, true)
	t = await _read(tree, panel)
	check.call(t.contains("等着当堂对质"), "arc_verdict_pending_live", t)
	dir.resolve_verdict(SID, "catch")
	t = await _read(tree, panel)
	check.call(t.contains("已落定，门派气运昌盛") and not t.contains("气运昌盛才能到"), "arc_resolved_prosper_shown", t)
	pages.open("character")
	t = await _read(tree, pages.character_page)
	check.call(t.contains("武当派 · ") and not t.contains("散人") and t.contains("武\n当\n派") and not t.contains("散\n人") and _fits(pages.character_page), "character_page_shows_member_sect", t)
	pages.open("sect")

	# ---------- 7. 出师 / 叛门 / 衰落封顶
	sm.try_promote(SID)
	sm.graduate(SID, true)
	t = await _read(tree, panel)
	check.call(t.contains("出师弟子") and t.contains("特权照旧保留") and _fits(panel), "graduated_view", t)
	pages.open("character")
	t = await _read(tree, pages.character_page)
	check.call(t.contains("武当派 · 出师弟子") and not t.contains("散人") and t.contains("武\n当\n派") and not t.contains("散\n人") and _fits(pages.character_page), "character_page_shows_graduated_sect", t)
	sm.states["tangmen"]["status"] = SectManager.STATUS_MEMBER
	check.call(sm.home_sect_id() == "tangmen", "current_sect_beats_graduated_one", sm.home_sect_id())
	pages.close()
	_fresh(gs, sm, dir, ms)
	gs.set_morality(15)
	sm.pass_trial(SID)
	sm.join_sect(SID)
	sm.grant_renown(SID, 100)
	check.call(panel.next_text(SID) == "已到气运上限 80", "renown_cap_hint", panel.next_text(SID))
	sm.betray(SID, "renounce")
	pages.open("sect")
	t = await _read(tree, panel)
	check.call(t.contains("叛出师门") and t.contains("追杀") and panel.stage.find_child("Runner", true, false) == null, "betrayed_hunted_view", t)
	check.call(t.contains("已失资格") and t.contains("已无缘出师") and _fits(panel), "betrayed_privileges_forfeited", t)
	pages.open("character")
	t = await _read(tree, pages.character_page)
	check.call(t.contains("江湖散人") and t.contains("散\n人") and not t.contains("武当派 · "), "character_page_drops_betrayed_sect", t)
	sm.states[SID]["status"] = SectManager.STATUS_EXPELLED
	check.call(sm.home_sect_id() == "", "expelled_has_no_home_sect", sm.home_sect_id())
	pages.close()

	# ---------- 8. 和对话 / 战斗互锁（审查 M3）
	pages.open("sect")
	dq.open_dialogue_for_npc(GATE)
	await tree.process_frame
	check.call(dq.is_dialogue_open and not pages.is_open and player.controls_locked, "dialogue_popping_up_closes_page_keeps_player_locked")
	dq.close_dialogue()
	pages.open("sect")
	main_node.call("request_sect_encounter", "wudang_hunt_squad", 1.0)
	await tree.process_frame
	check.call(main_node.get("in_battle_mode") and not pages.is_open, "entering_battle_closes_page")
	_press(main_node, KEY_G)
	await tree.process_frame
	pages.open("sect")
	check.call(not pages.is_open, "page_blocked_in_battle")
	main_node.call("_exit_battle_immediate")
	await tree.process_frame
	# 审查 M3 残余：切图墨幕中按 G 打不开页面，墨幕散后人能动
	router.travel_to("C01_luoyang_city", "from_east_road", false)
	await tree.process_frame
	_press(main_node, KEY_G)
	await tree.process_frame
	var opened_mid := pages.is_open
	for _i in range(240):
		if not router.is_transition_busy():
			break
		await tree.process_frame
	check.call(not opened_mid and not pages.is_open and not player.controls_locked, "page_blocked_during_travel_curtain", "opened_mid=%s" % opened_mid)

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
		sm.grant_renown(SID, 22)
		sm.try_promote(SID)
		var today := sm.dispatch_dailies(SID)
		if not today.is_empty():
			sm.complete_daily(SID, today[0])
	match scene:
		"confined":
			sm.report_deed("bully_weak")
		"graduated":
			sm.grant_renown(SID, 60)
			sm.try_promote(SID)
			WudangSectVerify._old_hand(sm)
			sm.start_arc(SID)
			sm.resolve_arc(SID, SectManager.FORTUNE_PROSPER)
			sm.try_promote(SID)
			sm.graduate(SID, true)
		"capped":
			sm.grant_renown(SID, 100)
		"hunted":
			sm.betray(SID, "renounce")
		"member":
			sm.grant_renown(SID, 20)
			sm.try_promote(SID)
			WudangSectVerify._old_hand(sm)
			dir.start_arc(SID)
	main_node.get_viewport().disable_3d = true
	(main_node.get("menu_pages") as MenuPages).open("sect")


static func _fresh(gs: GameStateStore, sm: SectManager, dir: SectStoryDirector, ms: MartialMeridianSystem) -> void:
	sm.reset_states()
	dir.reset_story()
	gs.set_morality(0)
	gs.set_flag("wudang_morning_sparring_habit", true)
	gs.stamina = gs.max_stamina
	if ms != null:
		ms.reset_to_showcase_state(false)


## 等页面重建完，读出上面所有的字
static func _read(tree: SceneTree, page: InkPage) -> String:
	await tree.process_frame
	await tree.process_frame
	return InkUIVerify._text(page.stage)


static func _fits(page: InkPage) -> bool:
	return InkUIVerify._overflow(page.stage) == "" and InkUIVerify._outside(page.stage, page.get_viewport_rect()) == ""


static func _press(main_node: Node, key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = true
	main_node.get_viewport().push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	main_node.get_viewport().push_input(up)
