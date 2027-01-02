class_name InkUIVerify
extends RefCounted

## 看板 #47、#82 无头门禁：--verify-ink-ui
## 图标栏和快捷键能开关七个全屏页面；人物、经脉、武学、任务、系统页显示的数和规则一致（门派页见 --verify-sect-panel）；
## 占位图都在、换图不用改代码；演示用的按键在正式界面里不响应。


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[INK_OK] %s %s" % [label, detail])
		else:
			print("[INK_FAIL] %s FAILED %s" % [label, detail])
			failures.append(label)

	var pages: MenuPages = main_node.get("menu_pages")
	var hud: CuihuHUD = main_node.get("hud")
	var gs: GameStateStore = main_node.get("game_state")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var sm: SectManager = main_node.get("sect_manager")
	var dq: DialogueQuestManager = main_node.get("dialogue_quest_manager")
	var player: PlayerController = main_node.get("player")
	var audio: AudioManager = main_node.get("audio_manager")
	var atmo: AtmosphereSystem = main_node.get("atmosphere_system")
	var ch := pages.character_page
	var mp := pages.meridian_page

	# ---------- 1. 主界面：演示控件收起，左上状态、右上图标
	check.call(not hud.demo_root.visible and not hud.demo_controls and not player.demo_controls, "demo_controls_hidden_by_default")
	check.call(hud.icon_bar.buttons.keys() == ["character", "meridian", "martial", "sect", "quest", "map", "system"], "icon_bar_lists_built_features_only", str(hud.icon_bar.buttons.keys()))
	var vp := main_node.get_viewport().get_visible_rect()
	dq.show_toast("学会了「绵掌」")
	await _settle(tree)
	var short_h := dq.toast_panel.size.y
	dq.show_toast("学会了「两仪剑」，可以在武学页面装上。剑法要佩剑才能用。声望 +5 · 银两 +20 · 武学点 +10 · 理药材 1/3，明日再去丹房找松鹤")
	dq.queue_toast("排队的下一条")
	await _settle(tree)
	var rows := dq.toast_lbl.get_line_count() # 行高跟着各系统的备用字体变，按行数算，不写死像素
	check.call(short_h < 80.0 and rows <= 3 and dq.toast_panel.size.y > short_h and dq.toast_panel.size.y < rows * (dq.toast_lbl.get_line_height() + 4.0) + 34.0 and absf(dq.toast_panel.get_global_rect().get_center().x - vp.get_center().x) < 2.0 and dq.toast_lbl.text.begins_with("学会了「两仪剑」"), "toast_fits_its_text", "%.0f / %.0f，%d 行，行高 %d" % [short_h, dq.toast_panel.size.y, rows, dq.toast_lbl.get_line_height()])
	dq._toast_timer = 0.001
	await _settle(tree)
	check.call(dq.toast_lbl.text == "排队的下一条" and dq.toast_panel.visible and dq.toast_panel.size.y < 80.0, "queued_toast_follows", dq.toast_lbl.text)
	dq.clear_toast()
	check.call(is_equal_approx(dq.tracker_panel.size.x, 302.0) and absf(dq.tracker_panel.get_global_rect().end.x - (vp.end.x - 28.0)) < 2.0, "tracker_keeps_right_edge", str(dq.tracker_panel.get_global_rect()))
	var bar_rect := hud.icon_bar.get_global_rect()
	check.call(vp.encloses(bar_rect) and not bar_rect.intersects(dq.tracker_panel.get_global_rect()), "icon_bar_on_screen_clear_of_tracker", "%s %s" % [bar_rect, dq.tracker_panel.get_global_rect()])
	var d := ms.compute_derived_stats(gs)
	check.call((hud.bars["hp"] as InkStatBar).max_value == int(d["max_hp"]) and (hud.bars["stamina"] as InkStatBar).value == gs.stamina, "hud_bars_match_state")
	gs.modify_stamina(-7)
	check.call((hud.bars["stamina"] as InkStatBar).value == gs.stamina, "hud_bar_follows_stamina", str(gs.stamina))
	gs.advance_shichen(1)
	check.call(hud.shichen_label.text == GameStateStore.SHICHEN_NAMES[int(gs.world_calendar["shichen_index"])], "hud_shows_shichen", hud.shichen_label.text)
	check.call(CuihuHUD._cn_day(1) == "一" and CuihuHUD._cn_day(10) == "十" and CuihuHUD._cn_day(21) == "二十一" and CuihuHUD._cn_day(30) == "三十", "day_numbers_in_chinese")
	hud.set_region_header("翠湖小筑 · HD-2D", "Godot 4.7")
	check.call(hud.region_label.text == "翠湖小筑", "region_label_drops_dev_text", hud.region_label.text)

	# ---------- 2. 演示按键不响应
	var season := atmo.get_season_name()
	var preset: int = main_node.get("active_preset")
	for k: Key in [KEY_B, KEY_C, KEY_T, KEY_L, KEY_F, KEY_3, KEY_V, KEY_U]:
		_press(main_node, k)
	await tree.process_frame
	check.call(atmo.get_season_name() == season and int(main_node.get("active_preset")) == preset and not bool(main_node.get("in_battle_mode"))
		and not bool(main_node.call("is_battle_transition_locked")) and not player.qi_aura_active, "demo_keys_do_nothing")
	hud.set_demo_controls(true)
	_press(main_node, KEY_C)
	check.call(atmo.get_season_name() != season and hud.demo_root.visible, "demo_flag_brings_keys_back")
	hud.set_demo_controls(false)

	# ---------- 3. 开关：按键、图标、互相切换
	_press(main_node, KEY_P)
	await _settle(tree)
	check.call(pages.current == "character" and pages.ui_layer.visible and ch.visible and player.controls_locked, "p_opens_character_and_locks_player")
	check.call(ch.get_global_rect().encloses(vp) and pages.ui_layer.layer > dq.ui_layer.layer, "page_covers_whole_screen", str(ch.get_global_rect()))
	_press(main_node, KEY_N)
	await _settle(tree)
	check.call(pages.current == "meridian" and mp.visible and not ch.visible, "n_switches_to_meridian")
	_press(main_node, KEY_B)
	_press(main_node, KEY_J)
	check.call(pages.is_open and not bool(main_node.call("is_battle_transition_locked")), "page_swallows_other_keys")
	_press(main_node, KEY_ESCAPE)
	await _settle(tree)
	check.call(not pages.is_open and not pages.ui_layer.visible and not player.controls_locked, "esc_closes_page_without_opening_menu")
	(hud.icon_bar.buttons["meridian"] as Button).pressed.emit()
	await _settle(tree)
	check.call(pages.current == "meridian", "icon_click_opens_page")
	(pages.icon_bar.buttons["meridian"] as Button).pressed.emit()
	check.call(not pages.is_open, "icon_click_again_closes")
	for row: Array in [["character", KEY_P], ["meridian", KEY_N], ["martial", KEY_K], ["sect", KEY_G], ["quest", KEY_O], ["system", KEY_ESCAPE]]:
		var id := str(row[0])
		if id != "system":
			pages.open("system") # 从别的页直接切过来也行；Esc 只在都关着时开系统页
		_press(main_node, row[1])
		await _settle(tree)
		var shown := pages.pages.values().filter(func(p: InkPage) -> bool: return p.visible)
		check.call(pages.current == id and shown == [pages.pages[id]] and player.controls_locked and (pages.icon_bar._reds[id] as Control).visible, "key_opens_" + id)
		check.call(_overflow(pages.page().stage) == "" and _outside(pages.page().stage, vp) == "", "text_fits_" + id, _overflow(pages.page().stage) + _outside(pages.page().stage, vp))
		_press(main_node, KEY_ESCAPE)
		check.call(not pages.is_open and not player.controls_locked, "esc_closes_" + id)
		(hud.icon_bar.buttons[id] as Button).pressed.emit()
		check.call(pages.current == id, "icon_opens_" + id)
		pages.close()
	pages.open("quest")
	await _settle(tree)
	var back := pages.quest_page.stage.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "返回")
	check.call(back.size() == 1, "back_button_on_page")
	(back[0] as Button).pressed.emit()
	check.call(not pages.is_open, "back_button_closes")

	# ---------- 4. 对话、战斗
	pages.open("character")
	dq.open_dialogue_for_npc("npc_master_zhou")
	check.call(dq.is_dialogue_open and not pages.is_open and player.controls_locked, "dialogue_closes_page_and_keeps_lock")
	check.call(not pages.open("meridian"), "page_blocked_in_dialogue")
	dq.close_dialogue()
	pages.open("meridian")
	main_node.call("_enter_battle_immediate")
	check.call(not pages.is_open and not pages.open("character"), "battle_closes_and_blocks_page")
	main_node.call("_exit_battle_immediate")
	await tree.process_frame

	# ---------- 5. 人物页内容
	pages.open("character")
	await _settle(tree)
	var text := _text(ch.stage)
	d = ms.compute_derived_stats(gs)
	check.call(text.contains(gs.character_name.substr(0, 1)) and text.contains(gs.get_origin_data().display_name) and text.contains("江湖散人"), "character_shows_identity")
	check.call(text.contains(str(int(d["atk"]))) and text.contains(str(int(d["max_hp"]))) and text.contains(str(gs.silver)), "character_shows_stats_and_silver")
	check.call(not ch.bag_items.any(func(it: String) -> bool: return gs.equipment_slots.values().has(it)), "bag_excludes_worn_items", str(ch.bag_items))
	gs.inventory_items.append("门禁试剑石")
	gs.state_changed.emit()
	await _settle(tree)
	ch.select("门禁试剑石")
	await _settle(tree)
	check.call(ch.detail_name_lbl.text == "门禁试剑石" and ch.item_icon("门禁试剑石") == "letter", "unknown_item_still_shows")
	gs.inventory_items.erase("门禁试剑石")
	var weapon := str(gs.equipment_slots["weapon"])
	ch.select(weapon)
	await _settle(tree)
	check.call(ch.detail_name_lbl.text == weapon, "worn_item_can_be_inspected", weapon)
	check.call(_overflow(ch.stage) == "", "character_text_fits", _overflow(ch.stage))

	check.call(ch.stance_btns.size() == 5 and text.contains("学识") and text.contains("善恶"), "stances_live_on_character_page")
	var other := "panni" if gs.stance_id != "panni" else "renshan"
	(ch.stance_btns[other] as Button).pressed.emit()
	await _settle(tree)
	check.call(gs.stance_id == other and (ch.stance_btns[other] as Button).tooltip_text.contains(str(GameStateStore.STANCES[other]["desc"])), "clicking_stance_changes_it", gs.stance_id)

	await _check_martial(check, main_node, pages, gs, ms)
	await _check_quest(check, main_node, pages, dq)
	await _check_system(check, main_node, pages, audio)

	# ---------- 6. 经脉页：总览、冲穴、洗穴，数目和规则一致
	ms.reset_all_meridians(false)
	ms.add_martial_points(3000)
	for i in range(4):
		ms.upgrade_internal_art(ms.primary_internal_id, 9)
	check.call(ms.get_available_meridian_points() > 0 and MeridianPage.any_affordable(ms) and hud.icon_bar.has_dot("meridian"), "red_dot_when_a_point_can_be_spent", str(ms.get_available_meridian_points()))
	pages.open("meridian")
	await _settle(tree)
	check.call(not mp.in_detail and _overflow(mp.stage) == "", "overview_text_fits", _overflow(mp.stage))
	for mid in MartialMeridianSystem.MERIDIAN_ORDER:
		mp.meridian_id = mid
		mp.rebuild()
		await _settle(tree)
		check.call(mp.words_bottom <= 614.0, "overview_%s_words_clear_the_points" % mid, str(mp.words_bottom))
	for mid in MartialMeridianSystem.MERIDIAN_ORDER:
		mp.meridian_id = mid
		mp.enter()
		await _settle(tree)
		var web := mp.stage.find_child("Node_0", true, false).get_parent() as Control
		var ok := true
		for i in range(mp.nodes().size()):
			var hit := mp.stage.find_child("Node_%d" % i, true, false) as Control
			ok = ok and hit != null and vp.encloses(hit.get_global_rect()) and web != null
		for i in [0, 4, 6, 9]:
			mp.node_index = i
			mp.rebuild()
			await _settle(tree)
			ok = ok and mp.words_bottom > 0.0 and mp.words_bottom <= 452.0
		check.call(ok and _overflow(mp.stage) == "", "detail_%s_nodes_and_text_fit" % mid, _overflow(mp.stage))
	mp.meridian_id = "ren"
	mp.enter()
	await _settle(tree)
	var before := ms.get_available_meridian_points()
	var cost := ms.click_cost("ren", 0, 0)
	mp.action_btn.pressed.emit()
	await _settle(tree)
	check.call(ms.node_level("ren", 0) == 1 and ms.get_available_meridian_points() == before - cost and mp.node_index == 0 and _text(mp.stage).contains("已点"), "open_node_spends_points")
	mp.pick_node(0)
	await _settle(tree)
	check.call(ms.node_level("ren", 0) == 2, "click_the_picked_node_to_press_it")
	mp.pick_node(4)
	await _settle(tree)
	check.call(mp.action_btn.disabled and _text(mp.stage).contains("先圆满"), "locked_node_says_what_comes_first")
	mp.open_node()
	check.call(ms.node_level("ren", 4) == 0, "locked_node_cannot_open")
	mp.wash_btn.pressed.emit()
	await _settle(tree)
	check.call(ms.get_meridian_spent_points("ren") == 0 and ms.get_available_meridian_points() == before, "wash_refunds_everything")
	_press(main_node, KEY_RIGHT)
	await _settle(tree)
	check.call(mp.meridian_id == "du" and mp.in_detail, "right_arrow_next_meridian")
	_press(main_node, KEY_ESCAPE)
	await _settle(tree)
	check.call(pages.is_open and not mp.in_detail, "esc_goes_back_to_overview_first")
	ms.press_node("ren", 0)
	ms.press_node("du", 0)
	mp.rebuild()
	mp.wash_all_btn.pressed.emit()
	mp.wash_all()
	await _settle(tree)
	check.call(ms.get_meridian_spent_points() > 0 and mp.wash_all_btn.text == "确定全洗" and _overflow(mp.stage) == "", "wash_all_needs_a_second_click")
	var hit := mp.wash_all_btn.get_global_rect()
	check.call(MartialMeridianSystem.MERIDIAN_ORDER.all(func(mid: String) -> bool:
		return not (mp.stage.find_child("Meridian_" + mid, true, false) as Control).get_global_rect().intersects(hit)), "wash_all_never_covers_a_meridian", str(hit))
	await SaveVerify._confirm_pause(tree)
	mp.wash_all_btn.pressed.emit()
	await _settle(tree)
	check.call(ms.get_meridian_spent_points() == 0 and mp.wash_all_btn.disabled, "wash_all_refunds_six_meridians")
	pages.close()

	# ---------- 7. 占位图：每个用到的名字都有图，穴位坐标齐全
	var missing := PackedStringArray()
	for mid in MartialMeridianSystem.MERIDIAN_ORDER:
		var lay: Dictionary = mp.layout.get(mid, {})
		var n := (ms.meridians_by_id[mid]["nodes"] as Array).size()
		if InkUI.tex("silhouettes/" + mid) == null or (lay.get("figure", []) as Array).size() != n or (lay.get("seated", []) as Array).size() != n or str(lay.get("label_side", "")).length() != n:
			missing.append(mid)
	for info: Array in MeridianPage.BONUS_INFO.values():
		if InkUI.tex("icons/stat_" + str(info[1])) == null:
			missing.append(str(info[1]))
	for it: String in ch._items:
		if InkUI.tex("items/" + ch.item_icon(it)) == null:
			missing.append(it)
	for mid in MartialMeridianSystem.MERIDIAN_ORDER:
		for nd: Dictionary in ms.meridians_by_id[mid]["nodes"]:
			for k: String in nd["bonuses"]:
				if not MeridianPage.BONUS_INFO.has(k):
					missing.append(k)
	for mid: String in MartialMeridianSystem.MERIDIAN_ORDER + ["sit"]:
		if InkUI.tex("figures/" + mid) == null:
			missing.append("figure " + mid)
	for n: String in ["diamond_on", "sect_mountain", "enso", "page_bg", "title_stroke", "button_grey"]:
		if InkUI.tex("ink/" + n) == null:
			missing.append(n)
	for qd: Dictionary in dq.quests_by_id.values():
		var it := str((qd.get("rewards", {}) as Dictionary).get("item", ""))
		if it != "" and not ch._items.has(it):
			missing.append(it)
	check.call(missing.is_empty(), "every_art_slot_has_a_placeholder", str(missing))

	if failures.is_empty():
		print("[INK_VERIFY_PASS] All %d ink UI checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		push_error("[INK_VERIFY_FAIL] " + str(failures))
		tree.quit(1)


## 武学页：升重、主副修、常用搭配、没学会的招式去哪学
static func _check_martial(check: Callable, main_node: Node, pages: MenuPages, gs: GameStateStore, ms: MartialMeridianSystem) -> void:
	var tree := main_node.get_tree()
	var m := pages.martial_page
	ms.reset_to_showcase_state(false)
	ms.add_martial_points(2000)
	gs.knowledge_level = 5
	pages.open("martial")
	await _settle(tree)
	check.call(m.tab == 0 and m.art_id == ms.primary_internal_id and _text(m.stage).contains(ms.get_primary_art().display_name), "martial_opens_on_primary_art")
	var rank := ms.get_internal_rank(m.art_id)
	var cost := ms.get_upgrade_cost_internal(m.art_id)
	var have := ms.martial_points
	m.upgrade_btn.pressed.emit()
	await _settle(tree)
	check.call(ms.get_internal_rank(m.art_id) == rank + 1 and ms.martial_points == have - cost and _text(m.stage).contains("第%s重，共十重" % MartialPage.TIER_CN[rank + 1]), "upgrade_art_spends_points")
	var art := ms.internal_arts_by_id[m.art_id] as InternalArtData
	var key := str(art.passive_bonuses.keys()[0])
	var want := MeridianPage.format_bonus(key, float(art.passive_bonuses[key]) * (1.0 + rank * MartialMeridianSystem.INTERNAL_RANK_STEP))
	check.call(_text(m.stage).contains(want), "art_bonus_grows_with_rank", want)
	# 页面写的数要和真正加到身上的一样：拿掉主修前后各算一次
	var with_art := int(ms.compute_derived_stats(gs)["atk"])
	var main_id := ms.primary_internal_id
	ms.primary_internal_id = ""
	var real := with_art - int(ms.compute_derived_stats(gs)["atk"])
	ms.primary_internal_id = main_id
	check.call(real > 0 and _text(m.stage).contains("+%d\n" % real), "art_bonus_matches_real_stats", "+%d" % real)
	while not ms.sub_internal_ids.is_empty():
		ms.remove_sub_internal(ms.sub_internal_ids[0])
	var spare: String = m.learned_arts().filter(func(a: String) -> bool: return a != ms.primary_internal_id)[0]
	m.pick_art(spare)
	await _settle(tree)
	m.sub_btn.pressed.emit()
	await _settle(tree)
	check.call(ms.sub_internal_ids == [spare] and _text(m.stage).contains("按六成算") and m.sub_btn.text == "卸下副修" and _overflow(m.stage) == "", "set_sub_art")
	m.save_preset(2)
	await _settle(tree)
	m.primary_btn.pressed.emit()
	await _settle(tree)
	check.call(ms.primary_internal_id == spare and m.primary_btn.disabled, "set_primary_art")
	m.preset_btns[2].pressed.emit()
	await _settle(tree)
	check.call(ms.primary_internal_id == art.art_id and ms.sub_internal_ids == [spare], "preset_round_trip")
	gs.martial_points = 0
	m.rebuild()
	check.call(m.upgrade_btn.disabled and _text(m.stage).contains("还差"), "cannot_afford_says_how_much")

	_press(main_node, KEY_TAB)
	await _settle(tree)
	check.call(m.tab == 1 and m.stage.find_children("Slot_*", "Button", true, false).size() == 6, "tab_key_shows_six_slots")
	var reach := {}
	for i in range(ms.skill_order.size()):
		_press(main_node, KEY_DOWN)
		await _settle(tree)
		reach[m.skill_id] = true
	check.call(reach.size() == ms.skill_order.size(), "arrow_keys_reach_every_move", str(reach.keys()))
	for sid in ms.skill_order:
		m.pick_skill(sid)
		await _settle(tree)
		var mult := float(BattleManager.skill_def(sid)["mult"])
		check.call(_overflow(m.stage) == "" and (not ms.is_learned(sid) or m.words_bottom <= 556.0) and (mult <= 0.0 or _text(m.stage).contains("%d%%" % roundi(mult * 100.0))), "move_matches_battle_" + sid, _overflow(m.stage))
	# 主修太极功时，运功这一页写的是守势
	var main_art := ms.primary_internal_id
	ms.primary_internal_id = InnerArts.TAIJI
	m.pick_skill("qi_channel")
	await _settle(tree)
	check.call(_text(m.stage).contains("守势") and _text(m.stage).contains("太极 2 层") and _text(m.stage).contains("4 回合") and _overflow(m.stage) == "", "taiji_art_changes_channel_page")
	ms.primary_internal_id = main_art
	# 换招：绝式那格换成太极剑，只动那一格；存进搭配、换回来再套用都对
	m.pick_slot(3)
	await _settle(tree)
	check.call(m.skill_id == "sword_array_ult" and m.equip_btn.disabled and m.stage.find_children("Skill_*", "Button", true, false).size() == 5, "slot_lists_only_its_own_moves")
	m.pick_skill("taiji_sword")
	await _settle(tree)
	var others := ms.equipped_skill_ids.filter(func(s: String) -> bool: return ms.slot_of(s) != 3)
	m.equip_btn.pressed.emit()
	await _settle(tree)
	check.call(ms.equipped_in_slot(3) == "taiji_sword" and ms.equipped_skill_ids.filter(func(s: String) -> bool: return ms.slot_of(s) != 3) == others and m.equip_btn.disabled and _overflow(m.stage) == "", "equip_swaps_one_slot", str(ms.equipped_skill_ids))
	ms.save_preset(2)
	ms.equip_skill("sword_array_ult")
	ms.apply_preset(2)
	check.call(ms.equipped_in_slot(3) == "taiji_sword" and ms.equipped_skill_ids.size() == 6, "preset_keeps_moves")
	ms.learned_skill_ranks.erase("dragon_pierce")
	m.pick_skill("dragon_pierce")
	await _settle(tree)
	check.call(m.skill_id != "dragon_pierce" and m.stage.find_child("Skill_dragon_pierce", true, false) == null, "unlearned_move_not_listed", m.skill_id)
	var ranks := ms.learned_skill_ranks.duplicate()
	for sid in ms.skills_for_slot(1):
		ms.learned_skill_ranks.erase(sid)
	m.pick_slot(1)
	await _settle(tree)
	check.call(m.skill_id == "" and m.upgrade_btn == null and _text(m.stage).contains("还没学会这一格") and _overflow(m.stage) == "", "empty_slot_page")
	ms.learned_skill_ranks = ranks
	check.call(m.learn_hint("basic_thrust").contains("周铁拳") and m.learn_hint("qi_channel").contains("清风使"), "village_moves_say_who_teaches", m.learn_hint("basic_thrust"))
	m.pick_skill("qi_channel")
	await _settle(tree)
	check.call(not _text(m.stage).contains("运功聚气") and _text(m.stage).contains(ms.get_primary_art().display_name), "channel_slot_named_after_art")
	ms.learned_internal_ranks[ms.primary_internal_id] = 3
	m.rebuild()
	await _settle(tree)
	var grade := "%s · 第三重" % ms.get_primary_art().tier_label
	var both := _text(m.stage).count(grade)
	m.art_id = ""
	m.upgrade_btn.pressed.emit()
	await _settle(tree)
	check.call(both == 2 and _overflow(m.stage) == "" and m.tab == 0 and m.art_id == ms.primary_internal_id and ms.get_internal_rank(m.art_id) == 3, "channel_slot_shows_the_art_rank", "%d %s" % [both, grade])
	m.set_tab(1)
	await _settle(tree)
	ms.reset_to_starter_state()
	m.set_tab(0)
	await _settle(tree)
	check.call(m.learned_arts().is_empty() == (m.upgrade_btn == null) and _overflow(m.stage) == "", "fresh_hero_page_is_fine")
	ms.reset_to_showcase_state(false)
	pages.close()


## 任务页：每个任务的字都放得下、分组对、能换追踪；见闻页按标记状态显示
static func _check_quest(check: Callable, main_node: Node, pages: MenuPages, dq: DialogueQuestManager) -> void:
	var tree := main_node.get_tree()
	var q := pages.quest_page
	var vp := q.get_viewport_rect()
	dq._init_quest_states()
	pages.open("quest")
	await _settle(tree)
	check.call(q.tab == 0 and _text(q.stage).contains("眼下没有要办的事") and _text(q.stage).contains("可以接的事"), "empty_hands_shown")
	var hidden := dq.quest_order.filter(func(id: String) -> bool: return bool((dq.quests_by_id[id] as Dictionary).get("hidden_until_started", false)))
	check.call(not hidden.is_empty() and hidden.all(func(id: String) -> bool: return not q.quest_btns.has(id)), "hidden_quests_stay_hidden", str(hidden))
	var bad := PackedStringArray()
	for id in dq.quest_order:
		dq.quest_states[id]["status"] = DialogueQuestManager.QuestStatus.ACTIVE
		for i in range((dq.quests_by_id[id]["steps"] as Array).size()):
			dq.quest_states[id]["step_index"] = i
			q.quest_id = id
			q.rebuild()
			await tree.process_frame
			var why := _overflow(q.stage) + _outside(q.stage, vp)
			if why != "" or _text(q.stage).count("现在该做这件") != 1:
				bad.append("%s/%d %s" % [id, i, why])
	check.call(bad.is_empty(), "every_quest_step_fits", str(bad))
	var last: String = dq.quest_order[-1]
	q.pick(last)
	await _settle(tree)
	if not q.track_btn.disabled:
		q.track_btn.pressed.emit()
	await _settle(tree)
	check.call(dq.tracked_quest_id() == last and q.track_btn.disabled and dq.tracker_title_lbl.text == str(dq.quests_by_id[last]["title"]), "track_button_changes_corner", dq.tracker_title_lbl.text)
	check.call(dq.export_state()["selected_quest_id"] == last, "tracking_is_saved")
	for junk: Variant in [null, "q_no_such", 7, {}]:
		var file := dq.export_state()
		file["selected_quest_id"] = junk
		if junk == null:
			file.erase("selected_quest_id")
		dq.selected_quest_id = last
		dq.import_state(file)
		check.call(dq.selected_quest_id == DialogueQuestManager.DEFAULT_TRACKED, "load_forgets_old_tracking_%s" % type_string(typeof(junk)), dq.selected_quest_id)
	dq.track_quest(last)
	dq.quest_states[last]["status"] = DialogueQuestManager.QuestStatus.COMPLETED
	check.call(dq.tracked_quest_id() != last and dq.tracked_quest_id() != "", "finished_quest_hands_over_tracking", dq.tracked_quest_id())
	q.rebuild()
	check.call(q.track_btn == null and _text(q.stage).contains("办完的事"), "finished_quest_listed_as_done")
	pages.close()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	dq.tracker_panel.gui_input.emit(click)
	check.call(pages.current == "quest", "corner_tracker_opens_quest_page")
	dq.world_sects_marked = false
	q.set_tab(1)
	await _settle(tree)
	var before := _text(q.stage)
	dq.world_sects_marked = true
	q.rebuild()
	await _settle(tree)
	check.call(not before.contains("已标记") and _text(q.stage).contains("已标记") and _overflow(q.stage) == "" and _outside(q.stage, vp) == "", "places_follow_marks", _overflow(q.stage))
	dq._init_quest_states()
	pages.close()


## 系统页的声音开关；存读档本身在 --verify-save
static func _check_system(check: Callable, main_node: Node, pages: MenuPages, audio: AudioManager) -> void:
	var s := pages.system_page
	pages.open("system")
	var muted := audio.is_muted()
	s.sound_btn.pressed.emit()
	check.call(audio.is_muted() != muted and s.sound_btn.text == "声音　" + ("开" if muted else "关"), "sound_toggle_on_system_page", s.sound_btn.text)
	s.sound_btn.pressed.emit()
	check.call(s.save_btns.size() == 3 and not s.save_btns.has("auto"), "autosave_slot_is_read_only")
	check.call(SystemPage.place_parts("武当山·玉虚宫") == ["武当山", "玉虚宫"] and SystemPage.place_parts("中原 · 洛阳城") == ["洛阳城", "中原"] and SystemPage.place_parts("翠湖小筑") == ["翠湖小筑", ""], "place_names_split")
	pages.close()
	await main_node.get_tree().process_frame


## 实机截图：--capture-ink-ui=<png>,<hud|character|meridian|ren|du|yang|yin|dai|chong|martial|skills|quest|places|ult|system|start>
static func setup_capture(main_node: Node, view: String) -> void:
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var dq: DialogueQuestManager = main_node.get("dialogue_quest_manager")
	var pages: MenuPages = main_node.get("menu_pages")
	if view == "system" or view == "start":
		SaveVerify.setup_capture(main_node, view)
		main_node.get_viewport().disable_3d = true
		return
	main_node.call("_on_preset_selected", 0)
	main_node.call("_apply_lighting_preset", false)
	ms.reset_to_showcase_state(false)
	ms.add_martial_points(3000)
	for i in range(3):
		ms.upgrade_internal_art(ms.primary_internal_id, 9)
	ms.reset_all_meridians(false)
	ms.bonus_meridian_points = 400
	ms.learned_internal_ranks["art_tuna_basic"] = 7
	MeridianVerify.open_path(ms, "ren", 4)
	for i: int in [0, 0, 1, 1, 2, 2, 5, 5, 5, 6, 7]:
		ms.press_node("ren", i)
	for pair: Array in [["du", 0], ["du", 1], ["yang", 0], ["yang", 0], ["yang", 0], ["yin", 0], ["chong", 0]]:
		ms.press_node(pair[0], pair[1])
	if view != "ren" and MartialMeridianSystem.MERIDIAN_ORDER.has(view):
		ms.bonus_meridian_points = 1500
		MeridianVerify.open_path(ms, view, 6)
		MeridianVerify.open_path(ms, view, 4)
		ms.press_node(view, 7)
	dq.accept_quest("q_bounty_heifeng_road", false)
	dq.world_sects_marked = true
	if view == "map": # 站在大路上看，去过洛阳和黑风官道
		main_node.world_router.travel_to("T02_heifeng_road_proto", "from_west", true)
		main_node.world_router.travel_to("C01_ly_south_gate", "from_road", true)
		main_node.world_router.travel_to("W00_world_map", "from_luoyang", true)
		main_node.player.set_pose(Vector3(186.0, 0.66, 97.8), 2, 0)
	if view == "hud":
		return
	main_node.get_viewport().disable_3d = true # 页面盖满全屏，截图时不必渲染后面的场景
	pages.open({"skills": "martial", "ult": "martial", "kaibei": "martial", "baichuan": "martial", "places": "quest"}.get(view, view if pages.pages.has(view) else "meridian"))
	if view in ["skills", "ult", "kaibei", "places"]:
		pages.page().set_tab(1)
	if view == "ult": # 装着武当剑法，正看绝式那一格
		for sid: String in ["taiyi_sword", "liuyun_sword", "liangyi_sword"]:
			ms.equip_skill(sid)
		pages.martial_page.pick_skill("taiji_sword")
	if view == "kaibei":
		pages.martial_page.pick_skill("kaibei_hand")
	if view == "baichuan":
		ms.learn(JianghuArts.BAICHUAN)
		pages.martial_page.pick_art(JianghuArts.BAICHUAN)
	if MartialMeridianSystem.MERIDIAN_ORDER.has(view):
		pages.meridian_page.meridian_id = view
		pages.meridian_page.enter()


static func _settle(tree: SceneTree) -> void:
	await tree.process_frame
	await tree.process_frame


static func _text(root: Node) -> String:
	var out := ""
	for l: Label in root.find_children("*", "Label", true, false):
		out += l.text + "\n"
	return out


## 单行字比自己的框宽，就会压到旁边的东西
static func _overflow(root: Node) -> String:
	for l: Label in root.find_children("*", "Label", true, false):
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF and not l.text.contains("\n") and l.get_minimum_size().x > l.get_parent_area_size().x + 1.0:
			return l.text
	return ""


## 画出屏幕外的字（滚动框里的不算）；没有就返回空串
static func _outside(root: Node, vp: Rect2) -> String:
	for l: Label in root.find_children("*", "Label", true, false):
		if l.text != "" and l.is_visible_in_tree() and not vp.encloses(l.get_global_rect()) and not _in_scroll(l):
			return "%s %s" % [l.text, l.get_global_rect()]
	return ""


static func _in_scroll(n: Node) -> bool:
	while n != null:
		if n is ScrollContainer:
			return true
		n = n.get_parent()
	return false


static func _press(main_node: Node, key: Key) -> void:
	SaveVerify._press(main_node, key)
