class_name WuxingVerify
extends RefCounted

## 五行门禁（看板 #105，规则在 wuxing.gd）

static var _bm: BattleManager
static var _main: Node


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	_main = main_node
	_bm = main_node.get("battle_manager")
	var gs: GameStateStore = main_node.get("game_state")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			stats["passed"] = int(stats["passed"]) + 1
			print("[WUXING_OK] %s %s" % [label, detail])
		else:
			failures.append(label)
			push_error("[WUXING_FAIL] %s %s" % [label, detail])
	_bm.use_prototype_hero_stats = false
	_bm.set_combat_rng_override(0.99)

	# 1. 每一行都有字、名、颜色、斗气、内功；每招、每个对手都分了五行
	var veins := MartialMeridianSystem.VEIN_ORDER
	check.call(veins.size() == 6 and veins.all(func(v: String) -> bool: return Wuxing.CHARS.has(v) and Wuxing.NAMES.has(v) and Wuxing.COLORS.has(v) and QiAuraVFX.VEIN_PRESETS.has(v) and BattleManager.VEIN_PILLARS.has(v) and ms.internal_arts_by_id.values().any(func(a: InternalArtData) -> bool: return a.vein_id == v)), "every_element_is_complete")
	check.call(ms.validate_data().is_empty(), "data_is_valid", str(ms.validate_data()))
	var plain: Array[String] = []
	var wudang: Array[String] = []
	for sid: String in BattleManager.WUDANG_SKILLS:
		if float(BattleManager.WUDANG_SKILLS[sid]["mult"]) > 0.0:
			wudang.append(str(Wuxing.skill_rule(sid)[0]))
	for sk: Dictionary in BattleManager.SKILLS + BattleManager.WUDANG_SKILLS.values() + JianghuArts.SKILLS.values() + [BattleManager.BARE_FIST]:
		if float(sk["mult"]) > 0.0 and Wuxing.skill_rule(str(sk["id"]))[0] == "":
			plain.append(str(sk["id"]))
	plain.sort()
	check.call(plain == ["bare_fist", "basic_thrust", "tongbei_fist", "wudang_fist"], "only_plain_moves_have_no_element", str(plain))
	check.call(wudang.all(func(v: String) -> bool: return v in ["chunyang", "guiyuan", ""]), "wudang_is_fire_and_mixed", str(wudang))
	var lost: Array[String] = []
	for enc: Dictionary in (EnemyAI.load_data()["encounters"] as Dictionary).values():
		for u: Dictionary in enc.get("units", []) + enc.get("allies", []):
			if not veins.has(str(u.get("vein", ""))):
				lost.append(str(u["id"]))
	check.call(lost.is_empty(), "every_enemy_has_element", str(lost))

	# 2. 一招能用上多少真气：混元顶替别的行八成，最高的一行顶替混元六成
	var by := {"chunyang": 40.0, "xuanyin": 24.0, "guiyuan": 10.0}
	check.call(is_equal_approx(Wuxing.line(by, "chunyang"), 48.0) and is_equal_approx(Wuxing.line(by, "jingang"), 8.0) and is_equal_approx(Wuxing.line(by, "guiyuan"), 34.0), "line_with_stand_ins")
	check.call(Wuxing.top_vein(by) == "chunyang" and Wuxing.top_vein({"chunyang": 30.0, "guiyuan": 60.0}) == "guiyuan" and Wuxing.top_vein({}) == "guiyuan", "ward_element_is_the_highest")

	# 3. 真气不够只减威力，最低四成
	gs.reset_to_new_game(false)
	ms.reset_to_showcase_state(false)
	_enter("wudang_spar_song")
	var hero := _bm.hero
	var foe := _bm.dummies[0]
	check.call(hero.vein == "chunyang" and foe.vein == "chunyang", "both_are_fire")
	hero.neili_by_vein = {"chunyang": 80.0}
	check.call(is_equal_approx(Wuxing.fulfil(hero, "zhenwu_sword"), 1.0) and is_equal_approx(Wuxing.fulfil(hero, "basic_thrust"), 1.0), "enough_is_full_power")
	hero.neili_by_vein = {"chunyang": 40.0}
	check.call(is_equal_approx(Wuxing.fulfil(hero, "zhenwu_sword"), 0.5), "half_short_is_half")
	hero.neili_by_vein = {"xuanyin": 40.0}
	check.call(is_equal_approx(Wuxing.fulfil(hero, "zhenwu_sword"), 0.4), "floor_40pct")
	ms.equip_skill("zhenwu_sword")
	_bm._sync_loadout()
	var raws: Array = [80.0, 40.0].map(func(n: float) -> int:
		hero.neili_by_vein = {"chunyang": n}
		return int(_bm.estimate_damage(hero, foe, 3, Vector2i(7, 5))["raw"]))
	check.call(raws[1] < raws[0] * 0.6 and raws[1] > 28, "shortfall_cuts_damage", str(raws))
	_leave()

	# 4. 生克只管摧破，敌我一样；预告和实打一致
	_enter("wudang_spar_song")
	foe = _bm.dummies[0]
	var p0 := Ward.skill_power(hero, "taiyi_sword")
	var got: Array = ["jingang", "chunyang", "xuanyin"].map(func(v: String) -> int:
		foe.vein = v
		return Ward.skill_power(hero, "taiyi_sword", foe))
	check.call(got[1] == p0 and absf(got[0] - p0 * 1.5) <= 1.0 and absf(got[2] - p0 * 0.7) <= 1.0, "break_x1_5_and_x0_7", "%d %s" % [p0, got])
	foe.vein = "xuanyin"
	var sk := EnemyAI.get_skill(str(foe.enemy_skill_ids[0]))
	check.call(absf(Ward.enemy_power(foe, sk, hero) - Ward.enemy_power(foe, sk) * 1.5) <= 1.0, "water_enemy_breaks_fire_hero_faster")
	foe.vein = "jingang"
	WardVerify._bm = _bm
	WardVerify._face(foe)
	foe.ward = 48
	var est := _bm.estimate_damage(hero, foe, 0, hero.grid_cell)
	_bm.execute_hero_skill(0, foe.grid_cell, Vector2i(1, 0), true)
	check.call(is_equal_approx(float(est["matchup"]), 1.5) and foe.ward == 48 - int(est["break_power"]), "hit_matches_preview")
	_leave()

	# 5. 厚土诀让护体更厚
	ms.reset_to_starter_state(false)
	ms.learn_internal_art("art_houtu")
	var s := ms.compute_derived_stats(gs)
	check.call(str(s["vein"]) == "houtu" and int(s["max_ward"]) == 33 and int(s["neili"]) == 30, "earth_art_thickens_ward", str(s["max_ward"]))

	# 6. 战斗中换前台：赔上整个回合，血气护体按百分比换算，打完换回来
	ms.reset_to_showcase_state(false)
	ms.learn_internal_art("art_wudang_taiji")
	ms.sub_internal_ids = ["art_tuna_basic", "art_wudang_taiji"]
	_enter("wudang_spar_song")
	hero.hp = hero.max_hp / 2
	hero.qi = hero.max_qi / 4
	hero.ward = hero.max_ward / 2
	_bm._refresh_hud_all()
	var hud := _bm.hud
	check.call(hud.front_seal.vein == "chunyang" and hud.back_seals[1].vein == "guiyuan" and hud.back_seals[2].vein == "", "seals_follow_the_arts")
	var round0 := _bm.round_number
	hud._press_back_seal(1)
	check.call(ms.primary_internal_id == "art_wudang_chunyang" and hud.skill_panel.visible and hud.skill_panel.get_text().contains("太极功"), "first_click_only_asks")
	hud._press_back_seal(1)
	check.call(ms.primary_internal_id == "art_wudang_taiji" and ms.sub_internal_ids == ["art_tuna_basic", "art_wudang_chunyang"] and hero.vein == "guiyuan" and _bm.round_number == round0 + 1 and _bm.phase != BattleManager.Phase.PLAYER_TURN, "second_click_swaps_and_ends_turn", str(ms.sub_internal_ids))
	var want_ward := roundi(hero.max_ward * 0.5) + roundi(hero.max_ward * hero.ward_regen)
	check.call(absf(hero.hp - hero.max_hp * 0.5) <= 1.0 and absf(hero.qi - hero.max_qi * 0.25) <= 1.0 and absi(hero.ward - want_ward) <= 1, "percentages_kept", "护体 %d/%d" % [hero.ward, hero.max_ward])
	check.call(str(_bm.skills[5]["name"]) == "太极功", "sixth_slot_follows_front")
	_bm.phase = BattleManager.Phase.PLAYER_TURN
	_bm._begin_hero_turn()
	check.call(_bm.can_switch_front(), "can_switch_at_turn_start")
	_bm.has_moved_this_turn = true
	check.call(not _bm.switch_front_art("art_wudang_chunyang"), "cannot_switch_after_moving")
	_bm.has_moved_this_turn = false
	_bm.skill_cooldowns.fill(0)
	hero.qi = hero.max_qi
	_bm.execute_hero_skill(4, hero.grid_cell + Vector2i(0, 1), Vector2i.ZERO, true)
	check.call(_bm.phase == BattleManager.Phase.PLAYER_TURN and not _bm.can_switch_front(), "cannot_switch_after_qinggong")
	_leave()
	check.call(ms.primary_internal_id == "art_wudang_chunyang" and ms.sub_internal_ids == ["art_tuna_basic", "art_wudang_taiji"], "front_restored_after_battle", str(ms.sub_internal_ids))
	# 连换两门，后台的顺序也要还原；战斗中关窗口，存进去的是原来那门
	_enter("wudang_spar_song")
	for id: String in ["art_tuna_basic", "art_wudang_taiji"]:
		_bm.phase = BattleManager.Phase.PLAYER_TURN
		_bm._begin_hero_turn()
		_bm.switch_front_art(id)
	check.call(ms.primary_internal_id == "art_wudang_taiji", "switched_twice")
	var sv: SaveManager = main_node.get("save_manager")
	sv.autosave_enabled = true
	sv._touched = true
	sv._rotate_auto = false
	sv.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	sv.autosave_enabled = false
	var saved := JSON.stringify((sv.read_slot("auto")["slot"] as SaveSlotData).martial_meridian)
	check.call(saved.contains('"primary_internal_id":"art_wudang_chunyang"') and saved.contains('"sub_internal_ids":["art_tuna_basic","art_wudang_taiji"]') and ms.sub_internal_ids == ["art_tuna_basic", "art_wudang_taiji"], "quit_in_battle_saves_the_real_front", str(ms.sub_internal_ids))
	# 停在后台印上离开战斗、又卸了一门，再进来不能出错；选了招就看招
	_bm.phase = BattleManager.Phase.PLAYER_TURN
	_bm._begin_hero_turn()
	_bm._refresh_hud_all()
	hud._press_back_seal(1)
	check.call(hud._art_hover == 1 and hud._art_armed, "seal_is_armed_before_leaving")
	_leave()
	ms.sub_internal_ids = ["art_tuna_basic"]
	_enter("wudang_spar_song")
	_bm._refresh_hud_all()
	check.call(hud._art_hover == -1 and not hud._art_armed, "hover_cleared_between_battles")
	_bm.phase = BattleManager.Phase.PLAYER_TURN
	_bm._begin_hero_turn()
	_bm._refresh_hud_all()
	hud._press_back_seal(0)
	_bm.select_skill(0)
	check.call(hud._art_hover == -1 and hud.skill_panel.get_text().contains(str(_bm.skills[0]["name"])), "picking_a_move_leaves_the_art_page")
	_leave()

	# 7. 界面：格子上的印、真气不够的印、选招写有几点要几点；不再写解释规则的字
	ms.reset_to_starter_state(false)
	for a: String in ["art_tuna_basic"]:
		ms.learn_internal_art(a)
	for k: String in ["taiyi_sword", "liuyun_sword", "heyun_step", "qi_channel"]:
		ms.learn_skill(k)
	gs.receive_practice_sword()
	_enter("wudang_spar_song")
	_bm._refresh_hud_all()
	var slots := _bm.hud.skill_slots
	check.call(slots[0].seal.vein == "chunyang" and slots[0].seal.fill < 1.0 and slots[4].seal.vein == "" and slots[5].seal.vein == "guiyuan", "slot_seals", "%.2f" % slots[0].seal.fill)
	_bm.select_skill(0)
	check.call(_bm.hud.skill_panel.get_text().contains("火真气 16 / 30"), "scroll_shows_have_and_need", _bm.hud.skill_panel.get_text().replace("\n", " "))
	WardVerify._face(_bm.dummies[0])
	check.call(not _bm.hud.float_text_layer.get_children().any(func(c: Node) -> bool: return str(c.get("text_str")).contains("行动力")), "no_rule_text_when_pressed")
	_leave()

	# 8. 木桩没有五行
	_enter(BattleManager.ENCOUNTER_TRAINING)
	check.call(_bm.dummies.all(func(u: BattleUnit) -> bool: return u.vein == "" and is_equal_approx(float(_bm.estimate_damage(hero, u, 0, hero.grid_cell)["matchup"]), 1.0)), "wooden_dummies_have_no_element")
	_leave()

	if failures.is_empty():
		print("[WUXING_VERIFY_PASS] All %d wuxing checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		print("[WUXING_VERIFY_FAIL] %s" % ", ".join(failures))
		tree.quit(1)


static func _enter(eid: String) -> void:
	_bm.set_encounter(eid)
	_main.call("_enter_battle_immediate", true)
	_bm.set_simulation_frozen(true)


static func _leave() -> void:
	_main.call("_exit_battle_immediate")


## 实机截图：--wuxing-shots=<目录>
static func capture(main_node: Node, dir: String) -> void:
	var tree := main_node.get_tree()
	_main = main_node
	_bm = main_node.get("battle_manager")
	WardVerify._bm = _bm
	var gs: GameStateStore = main_node.get("game_state")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	gs.reset_to_new_game(false)
	ms.reset_to_starter_state(false)
	for a: String in ["art_wudang_chunyang", "art_tuna_basic", "art_wudang_taiji", "art_houtu"]:
		ms.learn_internal_art(a)
	ms.learned_internal_ranks["art_wudang_chunyang"] = 4
	ms.learned_internal_ranks["art_wudang_taiji"] = 1
	ms.sub_internal_ids = ["art_tuna_basic", "art_wudang_taiji", "art_houtu"]
	for k: String in ["taiyi_sword", "tiger_claw", "liangyi_sword", "zhenwu_sword", "heyun_step", "qi_channel"]:
		ms.learn_skill(k)
	gs.receive_practice_sword()
	_bm.set_combat_rng_override(0.99)
	_enter("houshan_wolves")
	var cells: Array[Vector2i] = [Vector2i(8, 5), Vector2i(9, 4), Vector2i(9, 6), Vector2i(7, 3), Vector2i(6, 7)]
	var mix := ["jingang", "xuanyin", "houtu", "jinglei", "guiyuan"] # 为了一张图看全，临时改五行
	for i in range(_bm.dummies.size()):
		_bm.dummies[i].set_grid_cell(cells[i], true)
		_bm.dummies[i].vein = mix[i]
	_bm.hero.set_grid_cell(Vector2i(6, 5), true)
	_bm._begin_hero_turn()
	_bm.skill_cooldowns.fill(0)
	await WardVerify._shot(tree, dir + "/wuxing-1-turn.png", 1.0)
	_bm.hovered_cell = Vector2i(8, 5)
	_bm.select_skill(3)
	await WardVerify._shot(tree, dir + "/wuxing-2-preview.png", 0.6)
	ms.sub_internal_ids.clear() # 没有副修：真武荡魔剑的火不够
	ms.learned_internal_ranks["art_wudang_chunyang"] = 1
	_bm.apply_hero_growth_stats()
	_bm._refresh_hud_all()
	_bm._recompute_skill_preview()
	await WardVerify._shot(tree, dir + "/wuxing-2b-short.png", 0.6)
	ms.sub_internal_ids = ["art_tuna_basic", "art_wudang_taiji", "art_houtu"]
	_bm.cancel_skill_selection()
	_bm.hovered_cell = BattleGrid.INVALID_CELL
	_bm._refresh_hover_feedback()
	_bm.hud._hover_back_seal(1)
	await WardVerify._shot(tree, dir + "/wuxing-3-switch.png", 0.4)
	_leave()
	(main_node.get("menu_pages") as MenuPages).open("martial")
	await WardVerify._shot(tree, dir + "/wuxing-4-arts.png", 0.8)
	# 经脉和升重关卡（看板 #111）
	var pages := main_node.get("menu_pages") as MenuPages
	ms.bonus_meridian_points = 400
	ms.learned_internal_ranks["art_wudang_chunyang"] = 5
	MeridianVerify.open_path(ms, "yang", 4)
	MeridianVerify.open_path(ms, "ren", 2)
	ms.learned_internal_ranks["art_wudang_chunyang"] = 4 # 大穴歇着
	pages.meridian_page.meridian_id = "yang"
	pages.open("meridian")
	await WardVerify._shot(tree, dir + "/meridian-1-overview.png", 0.8)
	pages.meridian_page.enter()
	pages.meridian_page.node_index = 4
	pages.meridian_page.rebuild()
	await WardVerify._shot(tree, dir + "/meridian-2-gate.png", 0.8)
	ms.learned_skill_ranks["tiger_claw"] = 6
	pages.open("martial")
	pages.martial_page.set_tab(1)
	pages.martial_page.slot_idx = 1
	pages.martial_page.pick_skill("tiger_claw")
	await WardVerify._shot(tree, dir + "/meridian-3-move.png", 0.8)
	tree.quit(0)
