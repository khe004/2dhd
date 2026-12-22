class_name InkUIVerify
extends RefCounted

## 看板 #47 无头门禁：--verify-ink-ui
## 图标栏和快捷键能开关每个界面、和旧面板互不打架；人物页、经脉页显示的数和规则一致；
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
	var growth: GrowthPanelUI = main_node.get("growth_panel_ui")
	var sect: SectPanelUI = main_node.get("sect_panel_ui")
	var menu: SaveMenuUI = main_node.get("save_menu_ui")
	var audio: AudioManager = main_node.get("audio_manager")
	var atmo: AtmosphereSystem = main_node.get("atmosphere_system")
	var ch := pages.character_page
	var mp := pages.meridian_page

	# ---------- 1. 主界面：演示控件收起，左上状态、右上图标
	check.call(not hud.demo_root.visible and not hud.demo_controls and not player.demo_controls, "demo_controls_hidden_by_default")
	check.call(hud.icon_bar.buttons.keys() == ["character", "meridian", "martial", "sect", "quest", "system"], "icon_bar_lists_built_features_only", str(hud.icon_bar.buttons.keys()))
	var vp := main_node.get_viewport().get_visible_rect()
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
	check.call(not pages.is_open and not pages.ui_layer.visible and not player.controls_locked and not menu.is_open, "esc_closes_page_without_opening_menu")
	(hud.icon_bar.buttons["meridian"] as Button).pressed.emit()
	await _settle(tree)
	check.call(pages.current == "meridian", "icon_click_opens_page")
	(pages.icon_bar.buttons["meridian"] as Button).pressed.emit()
	check.call(not pages.is_open, "icon_click_again_closes")
	var legacy := [["martial", KEY_K, growth], ["sect", KEY_G, sect]]
	for row: Array in legacy:
		pages.open("character")
		_press(main_node, row[1])
		await _settle(tree)
		check.call(not pages.is_open and bool((row[2] as Node).get("is_open")) and player.controls_locked, "page_hands_over_to_" + str(row[0]))
		_press(main_node, KEY_P)
		check.call(not pages.is_open and bool((row[2] as Node).get("is_open")), str(row[0]) + "_panel_keeps_focus")
		(row[2] as Node).call("set_panel_visible", false)
	(hud.icon_bar.buttons["quest"] as Button).pressed.emit()
	check.call(dq.is_journal_open and not pages.is_open, "quest_icon_opens_journal")
	dq.set_journal_visible(false)
	(hud.icon_bar.buttons["system"] as Button).pressed.emit()
	check.call(menu.is_open, "system_icon_opens_menu")
	var muted := audio.is_muted()
	menu.sound_btn.pressed.emit()
	check.call(audio.is_muted() != muted and menu.sound_btn.text == ("声音：开" if muted else "声音：关"), "sound_toggle_in_system_menu", menu.sound_btn.text)
	menu.sound_btn.pressed.emit()
	check.call(not pages.open("character"), "page_blocked_while_menu_open")
	menu.close_menu()
	check.call(not player.controls_locked, "all_closed_unlocks_player")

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
		mp.enter()
		await _settle(tree)
		var web := mp.stage.find_child("Node_0", true, false).get_parent() as Control
		var ok := true
		for i in range(mp.nodes().size()):
			var hit := mp.stage.find_child("Node_%d" % i, true, false) as Control
			ok = ok and hit != null and vp.encloses(hit.get_global_rect()) and web != null
		check.call(ok and _overflow(mp.stage) == "", "detail_%s_nodes_and_text_fit" % mid, _overflow(mp.stage))
	mp.meridian_id = "ren"
	mp.enter()
	await _settle(tree)
	var before := ms.get_available_meridian_points()
	var cost := int((mp.nodes()[0] as Dictionary)["cost"])
	mp.action_btn.pressed.emit()
	await _settle(tree)
	check.call(ms.get_meridian_unlocked_count("ren") == 1 and ms.get_available_meridian_points() == before - cost and mp.node_index == 1, "open_node_spends_points")
	mp.pick_node(3)
	await _settle(tree)
	check.call(mp.action_btn.disabled and _text(mp.stage).contains("先打通"), "locked_node_says_what_comes_first")
	mp.open_node()
	check.call(ms.get_meridian_unlocked_count("ren") == 1, "locked_node_cannot_open")
	mp.wash_btn.pressed.emit()
	await _settle(tree)
	check.call(ms.get_meridian_unlocked_count("ren") == 0 and ms.get_available_meridian_points() == before, "wash_refunds_everything")
	_press(main_node, KEY_RIGHT)
	await _settle(tree)
	check.call(mp.meridian_id == "du" and mp.in_detail, "right_arrow_next_meridian")
	_press(main_node, KEY_ESCAPE)
	await _settle(tree)
	check.call(pages.is_open and not mp.in_detail, "esc_goes_back_to_overview_first")
	pages.close()
	sm.pass_trial("wudang")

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
	check.call(missing.is_empty(), "every_art_slot_has_a_placeholder", str(missing))

	if failures.is_empty():
		print("[INK_VERIFY_PASS] All %d ink UI checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		push_error("[INK_VERIFY_FAIL] " + str(failures))
		tree.quit(1)


## 实机截图：--capture-ink-ui=<png>,<hud|character|meridian|ren|du|yang|yin|dai|chong>
static func setup_capture(main_node: Node, view: String) -> void:
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var pages: MenuPages = main_node.get("menu_pages")
	main_node.call("_on_preset_selected", 0)
	main_node.call("_apply_lighting_preset", false)
	ms.add_martial_points(3000)
	for i in range(3):
		ms.upgrade_internal_art(ms.primary_internal_id, 9)
	ms.reset_all_meridians(false)
	for mid: String in ["ren", "ren", "ren", "du", "du", "yang", "yin", "chong"]:
		ms.allocate_meridian_node(mid, false)
	if view == "hud":
		return
	main_node.get_viewport().disable_3d = true # 页面盖满全屏，截图时不必渲染后面的场景
	pages.open("character" if view == "character" else "meridian")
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


static func _press(main_node: Node, key: Key) -> void:
	SaveVerify._press(main_node, key)
