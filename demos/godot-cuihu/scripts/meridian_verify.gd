class_name MeridianVerify
extends RefCounted

## 看板 #10 自动化无头门禁：--verify-meridian
## 覆盖断言：
##  1. martial_meridians.json 配置校验（五脉/五品阶/六脉/六招/版权出处标注）
##  2. 5 种自由出身初始化（先天四维/起行城镇/行囊/自定义姓名性别/不限入派/单套精灵与装备不改外观）
##  3. 善恶 5 档边界称号与双门槛校验（entry_min_morality / join_min_morality）、5 处世立场、年历、全局 Flag
##  4. JSON + Resource (SaveSlotData) 存档读写往返一致性与清理
##  5. 经脉点从心法每一重来、只算最高的四门、有封顶；一穴点三次，大穴的关口，上品招式四重七重的关口；旧存档退点
##  6. 五行相克的环、混元中立 + QiAuraVFX 各脉斗气映射
##  7. 1 主 3 副心法槽防重复/上限与跨脉互克耗气增加 + 副挂归元调和消除惩罚
##  8. 六脉穴位加点、BattleUnit 派生属性同步与非战斗 0 消耗无损洗点守恒
##  9. 3 槽一键流派预设保存与完整切换（心法 + 6招 + 六脉 + 斗气脉系）
## 10. BattleManager 防御保底 25% 精确公式防归零/防负与五脉战斗结算挂钩
## 11. 属性丹生涯耐受上限防线（前5颗100%、6-10颗50%、满10颗锁定、药王谷+2特权扩展）
## 12. K 键宣纸墨金成长面板开关（physical_keycode 不冲突 O/J）、同屏关键数值<=8、1280x720 零溢出、战斗中锁定洗点保护


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[MRD_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[MRD_FAIL] " + msg)
			failures.append(msg)

	var gs: GameStateStore = main_node.game_state
	var root_gs: GameStateStore = main_node.get_node_or_null("/root/GameState") as GameStateStore
	var ms: MartialMeridianSystem = main_node.martial_meridian_system
	var pages: MenuPages = main_node.menu_pages
	var cp := pages.character_page
	var mp := pages.martial_page
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager
	var bm: BattleManager = main_node.battle_manager
	var player: PlayerController = main_node.player
	var qi_vfx: QiAuraVFX = main_node.qi_aura_vfx
	var hud: CuihuHUD = main_node.hud

	# ------------------------------------------------------------------ 1. Core Init, /root/GameState Autoload & JSON Schema
	check.call(
		gs != null and root_gs != null and gs == root_gs
		and gs.get_parent() == tree.root
		and GameStateStore.instance == gs
		and ms != null and ms.get_game_state() == gs
		and dq != null and dq.get_game_state() == gs
		and cp.game_state == gs and mp.game_state == gs
		and bm != null and bm.game_state == gs,
		"gamestate_autoload_root_and_all_systems_unified",
		"parent=%s" % (gs.get_parent().name if gs != null and gs.get_parent() != null else "null")
	)
	var data_errs := ms.validate_data()
	check.call(data_errs.is_empty(), "martial_meridians_json_schema_and_copyright_notes_valid", str(data_errs))
	check.call(GameStateStore.SINGLE_SPRITE_BASELINE and not GameStateStore.EQUIPMENT_CHANGES_SPRITE_APPEARANCE, "phase3a_single_sprite_and_equip_no_paperdoll_contract")

	# ------------------------------------------------------------------ 1b. Origin Switch Debug Guard (Fresh Save vs Progressed vs Debug Flag)
	gs.reset_to_new_game(false)
	ms.reset_to_showcase_state(false)
	dq._init_quest_states()
	cp.debug_allow_origin_switch = false
	pages.open("character")
	await _settle(tree)
	var origin_fresh_before := gs.origin_id
	var fresh_can_switch := cp.can_switch_origin() and not cp.origin_btn.disabled
	cp.origin_btn.pressed.emit()
	check.call(fresh_can_switch and gs.origin_id != origin_fresh_before, "origin_switch_allowed_on_fresh_new_game", "%s->%s" % [origin_fresh_before, gs.origin_id])

	# Spending martial points MUST lock origin switch button with hint "出身仅限开局选定"
	var origin_locked_snap := gs.origin_id
	gs.set_martial_points(200) # 开局送的不够升一重
	var spend_up := ms.upgrade_internal_art("art_tuna_basic", gs.knowledge_level)
	await _settle(tree)
	var locked_after_spend := bool(spend_up.get("ok", false)) and not cp.can_switch_origin() and cp.origin_btn.disabled
	cp.next_origin()
	check.call(locked_after_spend and gs.origin_id == origin_locked_snap and cp.origin_btn.tooltip_text == "出身仅限开局选定", "origin_switch_locked_after_spending_mp_with_hint", cp.origin_btn.tooltip_text)

	# Debug flag debug_allow_origin_switch=true unlocks switch cleanly
	cp.debug_allow_origin_switch = true
	cp.rebuild()
	var debug_can_switch := cp.can_switch_origin() and not cp.origin_btn.disabled
	cp.origin_btn.pressed.emit()
	check.call(debug_can_switch and gs.origin_id != origin_locked_snap, "origin_switch_unlocked_by_debug_flag", "%s->%s" % [origin_locked_snap, gs.origin_id])
	cp.debug_allow_origin_switch = false
	pages.close()

	# ------------------------------------------------------------------ 1c. End-to-End Single Source of Truth: Bounty Quest -> GameState.grant_rewards -> P-Key Spend
	gs.reset_to_new_game(false)
	ms.reset_to_showcase_state(false)
	dq._init_quest_states()
	var e2e_mp0 := gs.martial_points
	var e2e_ag0 := gs.silver
	var e2e_mor0 := gs.morality
	var q_acc := dq.accept_quest("q_bounty_heifeng_road", false)
	# Accepting a quest also locks origin switching
	cp.rebuild()
	var locked_after_quest := not cp.can_switch_origin() and cp.origin_btn.disabled
	var q_done := dq.complete_quest("q_bounty_heifeng_road", false)
	check.call(
		q_acc and q_done and locked_after_quest
		and gs.martial_points == e2e_mp0 + 60
		and gs.silver == e2e_ag0 + 180
		and gs.morality == e2e_mor0 + 8
		and gs.inventory_items.has("威远镖局举荐信")
		and ms.martial_points == gs.martial_points
		and dq.martial_points == gs.martial_points
		and dq.silver == gs.silver
		and dq.morality == gs.morality,
		"bounty_quest_rewards_single_source_of_truth_in_gamestate",
		"mp=%d(+%d) ag=%d(+%d) mor=%d(+%d)" % [gs.martial_points, gs.martial_points - e2e_mp0, gs.silver, gs.silver - e2e_ag0, gs.morality, gs.morality - e2e_mor0]
	)

	# Immediately spend bounty-earned martial points on the martial page (K) to upgrade internal art!
	pages.open("martial")
	mp.set_tab(0)
	mp.pick_art("art_wudang_chunyang")
	await _settle(tree)
	var mp_before_p_spend := gs.martial_points
	var rank_before_p_spend := ms.get_internal_rank("art_wudang_chunyang")
	var upgrade_cost_p := ms.get_upgrade_cost_internal("art_wudang_chunyang")
	var page_shows_bounty := InkUIVerify._text(mp.stage).contains("\n%d\n" % mp_before_p_spend)
	mp.upgrade_btn.pressed.emit()
	await _settle(tree)
	check.call(
		page_shows_bounty
		and ms.get_internal_rank("art_wudang_chunyang") == rank_before_p_spend + 1
		and gs.martial_points == mp_before_p_spend - upgrade_cost_p
		and ms.martial_points == gs.martial_points
		and dq.martial_points == gs.martial_points,
		"bounty_mp_immediately_spendable_on_martial_page",
		"rank %d->%d mp %d->%d" % [rank_before_p_spend, ms.get_internal_rank("art_wudang_chunyang"), mp_before_p_spend, gs.martial_points]
	)
	pages.close()
	gs.reset_to_new_game(false)
	ms.reset_to_showcase_state(false)
	dq._init_quest_states()

	# ------------------------------------------------------------------ 2. All 5 Free Origins
	var expected_origins := {
		"wulin_heir": {"town": "江南·姑苏城", "str": 10, "cmp": 12, "con": 11, "agi": 10, "know": 1},
		"border_orphan": {"town": "关中·长安坊", "str": 12, "cmp": 10, "con": 10, "agi": 11, "know": 1},
		"poor_scholar": {"town": "中原·洛阳城", "str": 10, "cmp": 13, "con": 10, "agi": 10, "know": 2},
		"market_peddler": {"town": "中原·洛阳南市", "str": 10, "cmp": 10, "con": 11, "agi": 12, "know": 1},
		"mountain_herbalist": {"town": "巴蜀·成都西郊", "str": 11, "cmp": 10, "con": 12, "agi": 10, "know": 1},
	}
	check.call(gs.origin_order.size() == 5, "five_free_origins_registered", "count=%d" % gs.origin_order.size())
	var all_origins_ok := true
	var orig_detail := ""
	for oid in expected_origins.keys():
		var ok_apply := gs.apply_origin(oid, "测试侠客_" + oid, "female", {"strength": 1, "agility": 2})
		var od := gs.get_origin_data()
		var exp: Dictionary = expected_origins[oid]
		if not ok_apply or od == null or od.start_town_label != str(exp["town"]):
			all_origins_ok = false
			orig_detail = "town mismatch on %s" % oid
			break
		if gs.get_attr("strength") != int(exp["str"]) + 1 or gs.get_attr("comprehension") != int(exp["cmp"]) or gs.get_attr("constitution") != int(exp["con"]) or gs.get_attr("agility") != int(exp["agi"]) + 2:
			all_origins_ok = false
			orig_detail = "attr mismatch on %s: %s" % [oid, str(gs.get_all_attrs())]
			break
		if gs.knowledge_level != int(exp["know"]) or gs.origin_restricts_sect_join("wudang"):
			all_origins_ok = false
			orig_detail = "knowledge or sect lock mismatch on %s" % oid
			break
	check.call(all_origins_ok, "all_5_origins_init_attrs_town_and_unrestricted_sect", orig_detail)

	# Verify gender identity & 5-slot equipment NEVER swap 2D sprite texture
	var sprite_tex_before: Variant = player.sprite_mat.get_shader_parameter("albedo_tex")
	gs.set_character_identity("沈青霜", "female")
	var gear := {"weapon": "练功木剑", "robe": "青衫布袍", "boots": "轻便布履"} # 护腕、玉佩还没有东西可戴
	var worn_ok := true
	for sk: String in gear:
		gs.add_item(gear[sk])
		worn_ok = gs.equip_item(sk, gear[sk]) and gs.equipment_slots[sk] == gear[sk] and worn_ok
	var sprite_tex_after: Variant = player.sprite_mat.get_shader_parameter("albedo_tex")
	check.call(gs.character_name == "沈青霜" and gs.gender == "female" and gs.get_honorific() == "女侠" and worn_ok and sprite_tex_before == sprite_tex_after, "custom_name_gender_and_5slot_equip_keep_single_sprite")

	# ------------------------------------------------------------------ 3. Morality 5 Tiers, Dual Gates, 5 Stances, Calendar, Flags
	var tier_cases := [
		[150, 100, "侠名远扬"],
		[60, 60, "侠名远扬"],
		[59, 59, "正气"],
		[20, 20, "正气"],
		[19, 19, "常人"],
		[0, 0, "常人"],
		[-19, -19, "常人"],
		[-20, -20, "恶名"],
		[-59, -59, "恶名"],
		[-60, -60, "凶徒"],
		[-180, -100, "凶徒"],
	]
	var mor_ok := true
	var mor_detail := ""
	for tc in tier_cases:
		gs.set_morality(int(tc[0]))
		if gs.morality != int(tc[1]) or gs.get_morality_title() != str(tc[2]):
			mor_ok = false
			mor_detail = "in=%d got=%d/%s expect=%d/%s" % [int(tc[0]), gs.morality, gs.get_morality_title(), int(tc[1]), str(tc[2])]
			break
	check.call(mor_ok, "morality_clamp_and_5_tier_boundaries", mor_detail)

	# Dual-gate test (Wudang: entry >= -20, join >= +10, stance != weiwo)
	gs.set_morality(-10)
	gs.set_stance("zhongyong")
	var g_mid := gs.check_sect_morality_gates(-20, 10)
	check.call(bool(g_mid["can_enter"]) and not bool(g_mid["can_join"]), "dual_gate_entry_ok_join_blocked_at_minus10", str(g_mid))
	gs.set_morality(-25)
	var g_low := gs.check_sect_morality_gates(-20, 10)
	check.call(not bool(g_low["can_enter"]) and not bool(g_low["can_join"]), "dual_gate_both_blocked_at_minus25", str(g_low))
	gs.set_morality(18)
	var g_high := gs.check_sect_morality_gates(-20, 10)
	var j_ok := gs.can_join_sect(10, 100, ["weiwo"])
	gs.set_stance("weiwo")
	var j_weiwo := gs.can_join_sect(10, 100, ["weiwo"])
	check.call(bool(g_high["can_enter"]) and bool(g_high["can_join"]) and bool(j_ok["allowed"]) and not bool(j_weiwo["allowed"]), "dual_gate_join_ok_and_stance_weiwo_blocked")

	# All 5 stances + WorldCalendar + Global Flags
	var stances_ok := true
	for sid in GameStateStore.STANCE_ORDER:
		if not gs.set_stance(sid) or gs.stance_id != sid or gs.get_stance_label() == "":
			stances_ok = false
	check.call(stances_ok and GameStateStore.STANCE_ORDER.size() == 5, "all_5_stances_supported")
	gs.set_stance("renshan")
	gs.advance_shichen(14) # +1 day +2 shichen
	gs.advance_day(90)     # +1 season
	check.call(int(gs.world_calendar["day"]) == 2 and int(gs.world_calendar["season_index"]) == 2 and gs.get_calendar_text().contains("夏 · 七月初二"), "world_calendar_advances_shichen_day_season", gs.get_calendar_text())
	gs.set_flag("wudang_trial_passed", true)
	gs.set_flag("luoyang_reputation", 42)
	check.call(gs.has_flag("wudang_trial_passed") and int(gs.get_flag("luoyang_reputation", 0)) == 42, "global_flags_read_write")

	# ------------------------------------------------------------------ 4. 经脉点只从心法来，招式升重和关口
	ms.reset_to_showcase_state(false)
	gs.knowledge_level = 10
	ms.bonus_meridian_points = 0
	var per: Array = ms.rules["art_points"]
	var top := int(ms.rules["art_count"])
	check.call(ms.learned_internal_ranks.size() > top and ms.get_total_meridian_points_earned() == int(per[0]) * top, "only_the_best_arts_give_points", str(ms.get_total_meridian_points_earned()))
	ms.add_martial_points(20000)
	var had := ms.get_total_meridian_points_earned()
	var said := ms.points_gain("art_wudang_chunyang")
	var up := ms.upgrade_internal_art("art_wudang_chunyang", 10)
	check.call(ms.get_total_meridian_points_earned() - had == int(per[1]) and int(up["meridian_pts_gained"]) == int(per[1]) and said == int(per[1]), "each_rank_gives_points", str(up))
	for aid: String in ms.internal_arts_by_id:
		ms.learned_internal_ranks[aid] = 10
	ms.sync_story_points(999)
	check.call(ms.get_total_meridian_points_earned() == ms.max_points() and ms.points_gain("art_houtu") == 0, "everything_learned_stops_at_the_cap", str(ms.max_points()))
	var whole := 0
	for mid in MartialMeridianSystem.MERIDIAN_ORDER:
		whole += ms.full_cost(mid)
	check.call(ms.max_points() * 3 <= whole and ms.max_points() * 4 >= whole, "a_game_fills_under_a_third", "%d / %d" % [ms.max_points(), whole])
	ms.reset_to_showcase_state(false)
	ms.bonus_meridian_points = 0
	var sk_pts := ms.get_total_meridian_points_earned()
	check.call(bool(ms.upgrade_skill("dragon_pierce", 10)["ok"]) and ms.get_total_meridian_points_earned() == sk_pts, "skill_ranks_give_no_points")
	ms.sync_story_points(3)
	ms.sync_story_points(1)
	check.call(ms.bonus_meridian_points == 3, "story_points_never_shrink")

	# 一穴点三次；点过一次就能往后走，大穴要前一穴圆满
	ms.bonus_meridian_points = 1500
	ms.set_primary_internal("art_wudang_chunyang")
	ms.sub_internal_ids = ["art_tuna_basic"]
	ms.learned_internal_ranks["art_wudang_chunyang"] = 5
	check.call(ms.node_block("yang", 1) == "after" and str(ms.press_node("yang", 1)["reason"]) == "after", "nodes_open_in_order")
	ms.press_node("yang", 0)
	check.call(ms.node_block("yang", 1) == "" and ms.get_meridian_spent_points("yang") == ms.click_cost("yang", 0, 0), "one_click_is_enough_to_go_on")
	for i: int in [1, 2, 3, 5, 7]:
		ms.press_node("yang", i)
	check.call(ms.node_block("yang", 4) == "after", "big_node_needs_the_one_before_full")
	ms.press_node("yang", 3)
	ms.press_node("yang", 3)
	check.call(ms.node_block("yang", 3) == "full" and ms.node_block("yang", 4) == "", "three_clicks_fill_a_node")

	# 大穴头两次加属性，第三次给特效；心法换下去就歇着
	ms.press_node("yang", 4)
	ms.press_node("yang", 4)
	var two := ms.meridian_bonuses("yang")
	check.call(ms.active_perks("yang").is_empty(), "no_perk_before_full")
	ms.press_node("yang", 4)
	check.call(ms.active_perks("yang") == (["press"] as Array[String]) and ms.meridian_bonuses("yang") == two, "third_click_gives_the_perk", str(two))
	ms.learned_internal_ranks["art_wudang_chunyang"] = 4
	var asleep := ms.active_perks("yang").is_empty() and float(ms.meridian_bonuses("yang")["crit_rate"]) < float(two["crit_rate"])
	ms.learned_internal_ranks["art_tuna_basic"] = 7
	check.call(asleep and ms.active_perks("yang").size() == 1 and ms.is_node_full("yang", 4), "big_node_sleeps_and_mixed_rank7_wakes_it")
	open_path(ms, "yang", 8)
	ms.press_node("yang", 8)
	check.call(ms.node_block("yang", 9) == "art" and str(ms.press_node("yang", 9)["reason"]) == "art", "mixed_cannot_open_the_last_node")
	ms.learned_internal_ranks["art_wudang_chunyang"] = 8
	check.call(open_path(ms, "yang", 9) and ms.active_perks("yang") == (["press", "chain"] as Array[String]), "rank8_opens_the_last_node", str(ms.active_perks("yang")))
	ms.reset_all_meridians()
	for mid in MartialMeridianSystem.MERIDIAN_ORDER: # 每条脉走哪一边冲大穴都一样贵
		ms.reset_all_meridians()
		var path_ok := open_path(ms, mid, 4)
		var cost_a := ms.get_meridian_spent_points()
		ms.reset_all_meridians()
		check.call(path_ok and open_path(ms, mid, 6) and ms.get_meridian_spent_points() == cost_a and ms.active_perks().size() == 1, "either_branch_costs_the_same_" + mid, str(cost_a))
	ms.reset_all_meridians()
	ms.bonus_meridian_points = 0
	var broke := ms.get_available_meridian_points()
	for i in range(3):
		for _k in range(3):
			ms.press_node("du", i)
	for i: int in [3, 5, 7, 8]:
		for _k in range(3):
			ms.press_node("du", i)
	check.call(ms.get_available_meridian_points() >= 0 and ms.get_available_meridian_points() < broke and ms.check_meridian_conservation(), "never_spends_more_than_there_is", str(ms.get_available_meridian_points()))
	ms.bonus_meridian_points = 1500

	# 上品招式：四重要这条脉投够点数，七重要圆满一个大穴；洗掉以后重数还在，先按关口前那一重
	ms.reset_all_meridians()
	ms.learned_internal_ranks["art_tuna_basic"] = 1
	ms.learned_internal_ranks["art_wudang_chunyang"] = 5
	ms.learned_skill_ranks["tiger_claw"] = 3
	var stuck := str(ms.upgrade_skill("tiger_claw", 10).get("reason", ""))
	for i in range(3):
		for _k in range(3):
			ms.press_node("yang", i)
	check.call(ms.get_meridian_spent_points("yang") == int(ms.rules["spent_for_rank4"]), "three_full_nodes_reach_the_rank4_gate")
	var opened_up: bool = ms.upgrade_skill("tiger_claw", 10)["ok"]
	ms.learned_skill_ranks["tiger_claw"] = 6
	var stuck7 := str(ms.upgrade_skill("tiger_claw", 10).get("reason", ""))
	check.call(stuck == "meridian_closed" and opened_up and stuck7 == "meridian_closed" and ms.effective_skill_rank("tiger_claw") == 6, "high_tier_moves_stop_at_closed_nodes")
	check.call(not ms.can_raise("tiger_claw") and not ms.raise_rank("tiger_claw") and ms.can_raise("basic_thrust"), "seclusion_stops_at_closed_nodes")
	open_path(ms, "yang", 6)
	check.call(ms.can_raise("tiger_claw"), "one_full_big_node_opens_rank7")
	ms.learned_skill_ranks["tiger_claw"] = 3
	ms.reset_all_meridians()
	check.call(not ms.raise_rank("tiger_claw") and ms.get_skill_rank("tiger_claw") == 3, "seclusion_cannot_skip_the_first_gate")
	ms.learned_skill_ranks["tiger_claw"] = 6
	check.call(ms.get_skill_rank("tiger_claw") == 6 and ms.effective_skill_rank("tiger_claw") == 3 and ms.rank_gate("dragon_pierce").is_empty(), "washing_keeps_rank_but_caps_power")

	# 重数真的加威力：十重多两三成
	ms.learned_skill_ranks["basic_thrust"] = 10
	check.call(ms.skill_rank_mult("basic_thrust") >= 1.2 and ms.skill_rank_mult("basic_thrust") <= 1.3, "ten_ranks_add_two_to_three_tenths", "%.2f" % ms.skill_rank_mult("basic_thrust"))

	# 进了战斗也算数
	var hits: Array[int] = []
	for want_rank in [1, 10]:
		ms.learned_skill_ranks["basic_thrust"] = want_rank
		main_node.call("_enter_battle_immediate", true)
		hits.append(int(bm.estimate_damage(bm.hero, bm.dummies[0], 0, bm.hero.grid_cell)["raw"]))
		main_node.call("_exit_battle_immediate")
	check.call(hits[1] > hits[0] * 1.1, "rank_counts_in_battle", str(hits))

	# 切流派：心法不够的大穴不能跟着点开
	open_path(ms, "yang", 4)
	ms.save_preset(1)
	ms.learned_internal_ranks["art_wudang_chunyang"] = 4
	ms.apply_preset(1)
	check.call(ms.node_level("yang", 3) == 3 and ms.node_level("yang", 4) == 0, "preset_stops_at_closed_node", str(ms.meridian_levels["yang"]))
	ms.reset_all_meridians()
	ms.learned_internal_ranks["art_wudang_chunyang"] = 5

	# 读档照原样：心法换下去、正歇着的大穴也留着
	open_path(ms, "yang", 4)
	ms.learned_internal_ranks["art_wudang_chunyang"] = 4
	var kept := ms.meridian_levels.duplicate(true)
	ms.import_state(JSON.parse_string(JSON.stringify(ms.export_state())))
	check.call(ms.meridian_levels == kept and not ms.points_refunded, "loading_keeps_sleeping_nodes", str(ms.meridian_levels["yang"]))
	# 废掉心法，点数不够撑了：从后面退，剩下的还是一条通的线
	ms.learned_internal_ranks["art_wudang_chunyang"] = 10
	ms.bonus_meridian_points = 0
	ms.reset_all_meridians()
	open_path(ms, "yang", 4)
	var lost := ms.forget_internal_art("art_wudang_chunyang")
	var line_ok := range(1, 10).all(func(i: int) -> bool: return ms.node_level("yang", i) == 0 or ms.node_level("yang", int(ms.meridians_by_id["yang"]["nodes"][i]["after"])) > 0)
	check.call(int(lost["refunded_meridian_clicks"]) > 0 and ms.check_meridian_conservation() and line_ok, "forgetting_an_art_backs_out_from_the_end", str(ms.meridian_levels["yang"]))
	ms.learned_internal_ranks["art_wudang_chunyang"] = 5
	ms.set_primary_internal("art_wudang_chunyang")
	ms.bonus_meridian_points = 1500
	ms.reset_all_meridians()

	# 悟性省武学点，最多两成
	var costs: Array[int] = []
	var origin_com := gs.get_attr("comprehension") - int(gs.pill_attr_bonuses.get("comprehension", 0))
	for want in [10, 15, 60]:
		gs.pill_attr_bonuses["comprehension"] = want - origin_com
		costs.append(ms.get_upgrade_cost_internal("art_wudang_chunyang"))
	gs.pill_attr_bonuses["comprehension"] = 0
	check.call(costs[0] == 300 and costs[1] == 270 and costs[2] == 240, "comprehension_saves_points", str(costs))

	# 旧存档：重数和武学点照旧，穴位全退
	ms.press_node("ren", 0)
	ms.save_preset(0)
	var old_save := ms.export_state()
	old_save["growth_version"] = 2
	old_save.erase("meridian_levels")
	old_save["meridian_unlocked_counts"] = {"ren": 3, "du": 1}
	for pd: Dictionary in old_save["presets"]:
		pd.erase("meridian_levels")
		pd["meridian_allocations"] = {"ren": 3}
	var ranks_before := ms.learned_internal_ranks.duplicate()
	ms.import_state(old_save)
	check.call(ms.get_meridian_spent_points() == 0 and ms.learned_internal_ranks == ranks_before and ms.martial_points == int(old_save["martial_points"]) and ms.presets[0].meridian_levels.is_empty() and ms.points_refunded and ms.check_meridian_conservation(), "old_save_refunds_every_node")
	# 运功没有自己的重数：升不了、闭关悟不了，旧存档花掉的武学点退回来，只退一次
	ms.learn_skill("qi_channel")
	check.call(ms.get_upgrade_cost_skill("qi_channel") == 0 and not bool(ms.upgrade_skill("qi_channel")["ok"]) and not ms.can_raise("qi_channel"), "channel_has_no_rank_of_its_own")
	old_save = ms.export_state()
	(old_save["learned_skill_ranks"] as Dictionary)["qi_channel"] = 4
	ms.import_state(old_save)
	var once := ms.martial_points
	ms.import_state(ms.export_state())
	check.call(once == int(old_save["martial_points"]) + 25 * (1 + 2 + 3) and ms.martial_points == once and ms.get_skill_rank("qi_channel") == 1, "old_save_refunds_channel_ranks_once", "+%d" % (once - int(old_save["martial_points"])))

	# ------------------------------------------------------------------ 5. 五行相克（倍数在 wuxing_verify 里细查）与各脉斗气
	var ring := ["jingang", "jinglei", "houtu", "xuanyin", "chunyang"] # 每一个克后一个，最后一个克第一个
	var ring_ok := true
	for i in range(5):
		for j in range(5):
			var want := Wuxing.ADVANTAGE if j == (i + 1) % 5 else (Wuxing.DISADVANTAGE if i == (j + 1) % 5 else 1.0)
			ring_ok = ring_ok and is_equal_approx(Wuxing.matchup(ring[i], ring[j]), want)
		ring_ok = ring_ok and is_equal_approx(Wuxing.matchup("guiyuan", ring[i]), 1.0) and is_equal_approx(Wuxing.matchup(ring[i], "guiyuan"), 1.0)
	check.call(ring_ok, "five_element_ring_and_mixed_neutral")

	# Five-vein QiAuraVFX mapping & Layer 1 check across all 5 veins
	var vein_arts := {
		"jingang": "art_luohan_jingang",
		"jinglei": "art_taihua_yangqi",
		"xuanyin": "art_emei_shierzhuang",
		"chunyang": "art_wudang_chunyang",
		"houtu": "art_houtu",
		"guiyuan": "art_tuna_basic",
	}
	ms.learned_internal_ranks["art_houtu"] = 1
	var vfx_all_ok := true
	var seen_rims: Array[Color] = []
	for vid in MartialMeridianSystem.VEIN_ORDER:
		ms.set_primary_internal(str(vein_arts[vid]), false)
		ms.sync_qi_aura_vfx(qi_vfx, true)
		if qi_vfx.active_vein_id != vid:
			vfx_all_ok = false
		seen_rims.append(qi_vfx.get_style_accent_color())
	var vnodes := qi_vfx.get_all_visual_nodes()
	for vn in vnodes:
		if vn.layers != WaterSystem.LAYER_ABOVE_WATER:
			vfx_all_ok = false
	check.call(vfx_all_ok and seen_rims.size() == 6 and seen_rims[0] != seen_rims[1] and seen_rims[2] != seen_rims[3] and seen_rims[3] != seen_rims[4], "five_vein_qi_aura_vfx_distinct_palettes_and_layer1")
	ms.learned_internal_ranks.erase("art_houtu")

	# ------------------------------------------------------------------ 6. 1 Primary + 3 Sub Internals & Cross-Vein Conflict vs Guiyuan Harmonization
	ms.sub_internal_ids.clear()
	ms.set_primary_internal("art_wudang_chunyang", false) # chunyang
	var dup_pri := ms.add_sub_internal("art_wudang_chunyang", false)
	check.call(not bool(dup_pri["ok"]) and str(dup_pri["reason"]) == "already_primary", "sub_slot_rejects_primary_duplicate")
	var sub1 := ms.add_sub_internal("art_emei_shierzhuang", false) # xuanyin counters chunyang -> conflict!
	var harm_conflict := ms.compute_internal_harmony()
	var d_conflict := ms.compute_derived_stats(gs)
	check.call(bool(sub1["ok"]) and str(harm_conflict["status"]) == "conflict" and float(harm_conflict["qi_cost_penalty"]) > 0.0, "cross_vein_sub_triggers_qi_cost_penalty", str(harm_conflict))

	# Slotting Guiyuan harmonizes conflict!
	var sub2 := ms.add_sub_internal("art_tuna_basic", false) # guiyuan!
	var harm_fixed := ms.compute_internal_harmony()
	var d_fixed := ms.compute_derived_stats(gs)
	check.call(bool(sub2["ok"]) and str(harm_fixed["status"]) == "harmonized" and absf(float(harm_fixed["qi_cost_penalty"])) < 0.0001 and float(d_fixed["qi_cost_mult"]) < float(d_conflict["qi_cost_mult"]), "guiyuan_sub_harmonizes_cross_vein_conflict", str(harm_fixed))

	# Max 3 sub-slots enforced
	var sub3 := ms.add_sub_internal("art_taihua_yangqi", false)
	var sub4 := ms.add_sub_internal("art_luohan_jingang", false)
	check.call(bool(sub3["ok"]) and ms.sub_internal_ids.size() == 3 and not bool(sub4["ok"]) and str(sub4["reason"]) == "sub_slots_full", "max_3_sub_internal_slots_enforced")

	# ------------------------------------------------------------------ 7. Six Meridians Allocation + Non-Combat 0-Cost Lossless Reset
	ms.learned_internal_ranks["art_tuna_basic"] = 7 # 混元七重顶木行的大穴
	var total_pts_before_alloc := ms.get_total_meridian_points_earned()
	var base_stats := ms.compute_derived_stats(gs)
	for mid in MartialMeridianSystem.MERIDIAN_ORDER:
		for i in range(2): # 头两穴，两种属性都点到
			ms.press_node(mid, i)
		var a_res := ms.press_node(mid, 2, false)
		check.call(bool(a_res["ok"]), "meridian_allocate_" + mid, str(a_res))
	# 带脉头一个大穴「轻身」圆满：多走一格
	open_path(ms, "dai", 4)
	var grown_stats := ms.compute_derived_stats(gs)
	check.call(
		int(grown_stats["atk"]) > int(base_stats["atk"])
		and int(grown_stats["def_stat"]) > int(base_stats["def_stat"])
		and int(grown_stats["max_hp"]) > int(base_stats["max_hp"])
		and int(grown_stats["max_qi"]) > int(base_stats["max_qi"])
		and int(grown_stats["base_move"]) == int(base_stats["base_move"]) + 1,
		"meridians_increase_derived_battle_stats_and_dai_move_plus1",
		"atk %d->%d def %d->%d move %d->%d" % [int(base_stats["atk"]), int(grown_stats["atk"]), int(base_stats["def_stat"]), int(grown_stats["def_stat"]), int(base_stats["base_move"]), int(grown_stats["base_move"])]
	)
	check.call(ms.check_meridian_conservation() and ms.get_meridian_spent_points() > 0, "meridian_conservation_after_allocation")

	# Non-combat 0-cost lossless reset
	var silver_before_reset := gs.silver
	var reset_res := ms.reset_all_meridians(false)
	check.call(
		bool(reset_res["ok"])
		and int(reset_res["silver_cost"]) == 0
		and int(reset_res["lost_points"]) == 0
		and gs.silver == silver_before_reset
		and ms.get_meridian_spent_points() == 0
		and ms.get_available_meridian_points() == total_pts_before_alloc
		and ms.check_meridian_conservation(),
		"non_combat_lossless_zero_cost_meridian_reset",
		str(reset_res)
	)

	# ------------------------------------------------------------------ 8. 3-Slot Build Presets Save & 1-Click Switch
	# Configure Slot 0 (Chunyang + Ren 3 / Yang 2)
	ms.set_primary_internal("art_wudang_chunyang", false)
	ms.sub_internal_ids = ["art_tuna_basic"]
	open_path(ms, "ren", 2)
	open_path(ms, "yang", 1)
	ms.save_preset(0, "测试纯阳爆发")

	# Configure Slot 1 (Xuanyin + Yin 3 / Dai 2)
	ms.reset_all_meridians(false)
	ms.set_primary_internal("art_emei_shierzhuang", false)
	ms.sub_internal_ids = ["art_tuna_basic", "art_taihua_yangqi"]
	open_path(ms, "yin", 2)
	open_path(ms, "dai", 1)
	ms.save_preset(1, "测试玄阴灵动")

	# Configure Slot 2 (Jingang + Du 3 / Chong 2)
	ms.reset_all_meridians(false)
	ms.set_primary_internal("art_luohan_jingang", false)
	ms.sub_internal_ids = ["art_quanzhen_danding"]
	open_path(ms, "du", 2)
	open_path(ms, "chong", 1)
	ms.save_preset(2, "测试金刚铁壁")

	# Switch 2 -> 0 -> 1 -> 2 and assert full fidelity + strict conservation
	var sw0 := ms.apply_preset(0, false)
	var ok_sw0 := bool(sw0["ok"]) and ms.primary_internal_id == "art_wudang_chunyang" and ms.node_level("ren", 2) == 3 and ms.node_level("yang", 1) == 3 and ms.node_level("du", 0) == 0 and ms.check_meridian_conservation()
	var sw1 := ms.apply_preset(1, false)
	var ok_sw1 := bool(sw1["ok"]) and ms.primary_internal_id == "art_emei_shierzhuang" and ms.sub_internal_ids.size() == 2 and ms.node_level("yin", 2) == 3 and ms.node_level("dai", 1) == 3 and ms.check_meridian_conservation()
	var sw2 := ms.apply_preset(2, false)
	var ok_sw2 := bool(sw2["ok"]) and ms.primary_internal_id == "art_luohan_jingang" and ms.node_level("du", 2) == 3 and ms.node_level("chong", 1) == 3 and ms.check_meridian_conservation()
	check.call(ok_sw0 and ok_sw1 and ok_sw2, "three_slot_presets_full_roundtrip_and_conservation")

	# ------------------------------------------------------------------ 9. Attribute Pill Career Tolerance Cap Defense (5x100%, 5x50%, cap 10, +2 privilege)
	var str_before_pills := gs.get_attr("strength")
	var first5_ok := true
	for _i in range(5):
		var pr := gs.consume_attribute_pill("pill_strength")
		if not bool(pr["consumed"]) or int(pr["efficacy_pct"]) != 100 or int(pr["actual_gain"]) != 2:
			first5_ok = false
	var next5_ok := true
	for _i in range(5):
		var pr := gs.consume_attribute_pill("pill_strength")
		if not bool(pr["consumed"]) or int(pr["efficacy_pct"]) != 50 or int(pr["actual_gain"]) != 1:
			next5_ok = false
	var pill11_blocked := gs.consume_attribute_pill("pill_strength")
	check.call(
		first5_ok and next5_ok
		and gs.get_attr("strength") == str_before_pills + 15
		and not bool(pill11_blocked["consumed"])
		and str(pill11_blocked["reason"]) == "career_cap_reached"
		and bool(pill11_blocked["locked"]),
		"attribute_pill_tiered_decay_and_cap10_lock",
		"gain=%d pill11=%s" % [gs.get_attr("strength") - str_before_pills, str(pill11_blocked)]
	)

	# Privilege cap extension (e.g. 药王谷 +2 -> cap 12)
	gs.set_pill_cap_bonus(2)
	var p11_ext := gs.consume_attribute_pill("pill_strength")
	var p12_ext := gs.consume_attribute_pill("pill_strength")
	var p13_blocked := gs.consume_attribute_pill("pill_strength")
	check.call(
		bool(p11_ext["consumed"]) and int(p11_ext["efficacy_pct"]) == 50
		and bool(p12_ext["consumed"]) and int(p12_ext["efficacy_pct"]) == 50
		and not bool(p13_blocked["consumed"]) and str(p13_blocked["reason"]) == "career_cap_reached",
		"attribute_pill_privilege_cap_extension_plus2_then_locks"
	)

	# ------------------------------------------------------------------ 10. Save / Load Roundtrip (JSON + Resource SaveSlotData)
	var tmp_json := "user://verify_meridian_tmp_slot.json"
	var tmp_res := "user://verify_meridian_tmp_slot.tres"
	var snap_name := gs.character_name
	var snap_origin := gs.origin_id
	var snap_morality := gs.morality
	var snap_stance := gs.stance_id
	var snap_str := gs.get_attr("strength")
	var snap_mp := ms.martial_points
	var snap_pri := ms.primary_internal_id
	var snap_du := ms.node_level("du", 2)
	var snap_cal := gs.get_calendar_text()

	var sv_j := gs.save_to_json(tmp_json, ms, "verify_json")
	var sv_r := gs.save_to_resource(tmp_res, ms, "verify_res")
	check.call(bool(sv_j["ok"]) and bool(sv_r["ok"]), "save_json_and_resource_succeeded")

	# Mutate everything to prove load actually restores state
	gs.apply_origin("poor_scholar", "临时改名", "male")
	gs.set_morality(-80)
	gs.set_stance("panni")
	gs.set_pill_cap_bonus(0)
	gs.pill_eaten_counts.clear()
	gs.pill_attr_bonuses = {"strength": 0, "comprehension": 0, "constitution": 0, "agility": 0}
	ms.reset_to_showcase_state(false)

	var ld_j := gs.load_from_json(tmp_json, ms)
	var json_rt_ok := (
		bool(ld_j["ok"])
		and gs.character_name == snap_name
		and gs.origin_id == snap_origin
		and gs.morality == snap_morality
		and gs.stance_id == snap_stance
		and gs.get_attr("strength") == snap_str
		and ms.martial_points == snap_mp
		and ms.primary_internal_id == snap_pri
		and ms.node_level("du", 2) == snap_du
		and gs.get_calendar_text() == snap_cal
		and gs.get_pill_career_cap() == 12
		and ms.check_meridian_conservation()
	)
	check.call(json_rt_ok, "json_save_load_roundtrip_exact")

	# Mutate again and verify Resource (.tres) SaveSlotData roundtrip
	gs.apply_origin("border_orphan", "改名二", "male")
	ms.reset_to_showcase_state(false)
	var ld_r := gs.load_from_resource(tmp_res, ms)
	var res_rt_ok := (
		bool(ld_r["ok"])
		and gs.character_name == snap_name
		and gs.origin_id == snap_origin
		and gs.morality == snap_morality
		and gs.get_attr("strength") == snap_str
		and ms.primary_internal_id == snap_pri
		and ms.node_level("du", 2) == snap_du
		and ms.check_meridian_conservation()
	)
	check.call(res_rt_ok, "resource_save_load_roundtrip_exact")
	GameStateStore.delete_save_file(tmp_json)
	GameStateStore.delete_save_file(tmp_res)

	# ------------------------------------------------------------------ 11. BattleManager 25% Defense Floor & Five-Vein Combat Hooks
	var d_norm := BattleManager.compute_effective_def(100.0, 0.10, 0.0)
	var d_mix := BattleManager.compute_effective_def(100.0, 0.30, 20.0) # 70 - 20 = 50
	var d_pct_floor := BattleManager.compute_effective_def(100.0, 0.95, 0.0) # clamped to 25.0
	var d_flat_floor := BattleManager.compute_effective_def(100.0, 0.0, 999.0) # clamped to 25.0
	var d_both_floor := BattleManager.compute_effective_def(80.0, 1.50, 200.0) # clamped to 20.0
	check.call(
		absf(d_norm - 90.0) < 0.001
		and absf(d_mix - 50.0) < 0.001
		and absf(d_pct_floor - 25.0) < 0.001
		and absf(d_flat_floor - 25.0) < 0.001
		and absf(d_both_floor - 20.0) < 0.001,
		"battle_manager_effective_def_25pct_floor_formula",
		"norm=%.1f mix=%.1f pct=%.1f flat=%.1f both=%.1f" % [d_norm, d_mix, d_pct_floor, d_flat_floor, d_both_floor]
	)

	# Verify live BattleUnit & estimate_damage integration with 25% floor
	main_node._enter_battle_immediate(true)
	await tree.process_frame
	bm.apply_hero_growth_stats()
	var tgt := bm.dummies[0] # def_stat = 32 -> 25% floor = 8.0
	tgt.armor_shred_turns = 2
	tgt.armor_shred_pct = 0.90
	tgt.flat_armor_shred = 500.0
	var unit_eff_def := tgt.get_effective_def()
	check.call(absf(unit_eff_def - float(tgt.def_stat) * 0.25) < 0.001, "battle_unit_shred_clamps_to_25pct_floor", "base=%d eff=%.2f" % [tgt.def_stat, unit_eff_def])

	tgt.armor_shred_turns = 0
	tgt.armor_shred_pct = 0.0
	tgt.flat_armor_shred = 0.0
	bm.hero.qi_buff_turns = 0
	bm.hero.vein = "jingang"
	var by_element: Array = ["jinglei", "chunyang", "guiyuan"].map(func(v: String) -> int:
		tgt.vein = v
		return int(bm.estimate_damage(bm.hero, tgt, 0, Vector2i(7, 5))["raw"]))
	check.call(by_element[0] == by_element[1] and by_element[1] == by_element[2], "element_matchup_leaves_damage_alone", str(by_element))

	# ------------------------------------------------------------------ 11b. All 4 Meridian Combat Fields Live Settlement (Before vs After Investing)
	# Ensure plenty of meridian points for testing each meridian cleanly
	gs.knowledge_level = 3
	ms.reset_all_meridians(false)
	ms.set_primary_internal("art_wudang_chunyang", false)
	ms.sub_internal_ids = ["art_tuna_basic"]
	ms.bonus_meridian_points = 400
	ms.learned_internal_ranks["art_wudang_chunyang"] = 8
	ms.learned_internal_ranks["art_tuna_basic"] = 7 # 混元七重顶得了别的脉的大穴

	# (1) front_dr_bonus: reduces FRONT damage, leaves SIDE/BACK intact, coordinates with guard_turns capped <= 0.70
	bm.set_encounter(BattleManager.ENCOUNTER_BANDITS)
	bm.restart_battle(true)
	bm.set_simulation_frozen(true)
	bm.set_combat_rng_override(0.99)
	bm.apply_hero_growth_stats()
	var lb: BattleUnit = bm.dummies[0]
	bm.hero.set_grid_cell(Vector2i(6, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	lb.set_grid_cell(Vector2i(7, 5), true)
	lb.set_facing_dir(Vector2i(-1, 0))
	var du_before_dr := bm.hero.front_dr_bonus
	var front_est_no_du := EnemyAI.estimate_enemy_damage(lb, bm.hero, "iron_arm_cleave", lb.grid_cell)
	bm.apply_hero_growth_stats()
	bm.hero.front_dr_bonus = 0.10
	bm.hero.set_grid_cell(Vector2i(6, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	var du_after_dr := bm.hero.front_dr_bonus
	var front_est_with_du := EnemyAI.estimate_enemy_damage(lb, bm.hero, "iron_arm_cleave", lb.grid_cell)
	# Isolate exact front_dr multiplier at same def_stat & check SIDE/BACK unaffected
	var saved_def := bm.hero.def_stat
	bm.hero.def_stat = 58
	bm.hero.front_dr_bonus = 0.0
	var iso_front_est0 := EnemyAI.estimate_enemy_damage(lb, bm.hero, "iron_arm_cleave", Vector2i(7, 5))
	var iso_front_0 := int(iso_front_est0["damage"])
	var iso_front_base := float(iso_front_est0["base"])
	var iso_side_0 := int(EnemyAI.estimate_enemy_damage(lb, bm.hero, "iron_arm_cleave", Vector2i(6, 4))["damage"])
	bm.hero.front_dr_bonus = du_after_dr
	var iso_front_1 := int(EnemyAI.estimate_enemy_damage(lb, bm.hero, "iron_arm_cleave", Vector2i(7, 5))["damage"])
	var iso_side_1 := int(EnemyAI.estimate_enemy_damage(lb, bm.hero, "iron_arm_cleave", Vector2i(6, 4))["damage"])
	# Real hit check through _resolve_bandit_hit
	bm.hero.ward_broken = 2 # 破体时伤害全额，不混进护体的三成
	var du_outer := int(InnerInjury.preview(bm.hero, iso_front_1, InnerInjury.ENEMY_SHARE)["outer"]) # 有一成是内伤，不扣气血
	var hp_pre_du_hit := bm.hero.hp
	var du_hit_res := {"damage": 0, "relation": "", "knockback": false, "blocked": false}
	bm._resolve_bandit_hit(lb, bm.hero, "iron_arm_cleave", EnemyAI.get_skill("iron_arm_cleave"), Vector2i(-1, 0), du_hit_res)
	# Guard + front_dr coordination & <= 0.70 cap check
	bm.hero.guard_turns = 2
	bm.hero.guard_front_dr = 0.35
	bm.hero.front_dr_bonus = 0.10
	var stacked_dr_45 := bm.hero.get_effective_front_dr()
	bm.hero.front_dr_bonus = 0.50
	var stacked_dr_cap := bm.hero.get_effective_front_dr()
	bm.hero.guard_turns = 0
	bm.hero.def_stat = saved_def
	check.call(
		absf(du_before_dr) < 0.0001
		and absf(du_after_dr - 0.10) < 0.001
		and int(front_est_with_du["damage"]) < int(front_est_no_du["damage"])
		and iso_front_1 == int(round(iso_front_base * (1.0 - du_after_dr)))
		and iso_front_1 < iso_front_0
		and iso_side_1 == iso_side_0
		and hp_pre_du_hit - bm.hero.hp == du_outer
		and absf(stacked_dr_45 - 0.45) < 0.001
		and absf(stacked_dr_cap - BattleUnit.MAX_FRONT_DR) < 0.001,
		"front_dr_and_guard_cap70_settled",
		"dr=%.2f base=%.2f front %d->%d side=%d/%d stack=%.2f cap=%.2f" % [du_after_dr, iso_front_base, iso_front_0, iso_front_1, iso_side_0, iso_side_1, stacked_dr_45, stacked_dr_cap]
	)

	# (2) 带脉 dodge_rate: strictly 0 when uninvested (never dodges even at rng=0.0), dodges + "闪避!" popup after investing
	ms.reset_all_meridians(false)
	bm.restart_battle(true)
	bm.set_simulation_frozen(true)
	bm.apply_hero_growth_stats()
	lb = bm.dummies[0]
	bm.hero.set_grid_cell(Vector2i(6, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	lb.set_grid_cell(Vector2i(7, 5), true)
	lb.set_facing_dir(Vector2i(-1, 0))
	var dodge_rate_uninvested := bm.hero.dodge_rate
	bm.set_combat_rng_override(0.0) # Most favorable roll possible
	var hp_no_dai := bm.hero.hp
	var hit_no_dai := {"damage": 0, "relation": "", "knockback": false, "blocked": false}
	bm._resolve_bandit_hit(lb, bm.hero, "iron_arm_cleave", EnemyAI.get_skill("iron_arm_cleave"), Vector2i(-1, 0), hit_no_dai)
	var uninvested_never_dodged := (absf(dodge_rate_uninvested) < 0.0001 and not bool(hit_no_dai.get("dodged", false)) and bm.hero.hp < hp_no_dai)

	open_path(ms, "dai", 4)
	bm.apply_hero_growth_stats()
	bm.hero.set_grid_cell(Vector2i(6, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	var dodge_rate_invested := bm.hero.dodge_rate
	bm.hud.clear_floating_texts()
	bm.set_combat_rng_override(0.01)
	var hp_pre_dodge := bm.hero.hp
	var hit_dodged := {"damage": 0, "relation": "", "knockback": false, "blocked": false}
	bm._resolve_bandit_hit(lb, bm.hero, "iron_arm_cleave", EnemyAI.get_skill("iron_arm_cleave"), Vector2i(-1, 0), hit_dodged)
	var dodge_popup_found := false
	for pop in bm.hud.float_text_layer.get_children():
		if pop.get("text_str") != null and str(pop.get("text_str")).contains("闪避"):
			dodge_popup_found = true
			break
	# Also verify high roll (0.99) still hits normally
	bm.set_combat_rng_override(0.99)
	var hit_high_roll := {"damage": 0, "relation": "", "knockback": false, "blocked": false}
	bm._resolve_bandit_hit(lb, bm.hero, "iron_arm_cleave", EnemyAI.get_skill("iron_arm_cleave"), Vector2i(-1, 0), hit_high_roll)
	check.call(
		uninvested_never_dodged
		and dodge_rate_invested >= 0.04
		and bool(hit_dodged.get("dodged", false))
		and int(hit_dodged["damage"]) == 0
		and bm.hero.hp < hp_pre_dodge # high-roll hit landed
		and not bool(hit_high_roll.get("dodged", false))
		and dodge_popup_found,
		"meridian_dai_dodge_zero_before_and_dodges_with_popup_after",
		"dr0=%.2f dr1=%.2f dodged=%s popup=%s" % [dodge_rate_uninvested, dodge_rate_invested, str(hit_dodged.get("dodged", false)), str(dodge_popup_found)]
	)

	# (3) 阳脉 crit_rate
	bm.set_encounter(BattleManager.ENCOUNTER_TRAINING)
	ms.reset_all_meridians(false)
	bm.restart_battle(true)
	bm.set_simulation_frozen(true)
	bm.apply_hero_growth_stats()
	var d_crit: BattleUnit = bm.dummies[0]
	bm.hero.set_grid_cell(Vector2i(7, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	bm.set_combat_rng_override(0.0) # Should NOT crit when yang=0 (crit_rate==0)
	bm._begin_hero_turn()
	var s_no_yang := bm.execute_hero_skill(0, Vector2i(8, 5), Vector2i(1, 0), true)
	var hit_no_yang: Dictionary = (s_no_yang["hits"] as Array)[0]
	var no_yang_ok := (
		absf(bm.hero.crit_rate) < 0.0001
		and not bool(hit_no_yang["crit"])
		and absf(bm.hero.atb) < 0.01
	)

	open_path(ms, "yang", 4)
	bm.restart_battle(true)
	bm.set_simulation_frozen(true)
	bm.apply_hero_growth_stats()
	d_crit = bm.dummies[0]
	d_crit.hp = 600
	bm.hero.set_grid_cell(Vector2i(7, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	bm.combat_rng_override = -1.0
	bm.combat_rng_hook = func(kind: String, _a: BattleUnit, _d: BattleUnit) -> float:
		return 0.01 if kind == "crit" else 0.99
	bm._begin_hero_turn()
	var s_with_yang := bm.execute_hero_skill(0, Vector2i(8, 5), Vector2i(1, 0), true)
	var hit_with_yang: Dictionary = (s_with_yang["hits"] as Array)[0]
	var expected_crit_dmg := int(round(float(hit_with_yang["base_damage"]) * bm.hero.crit_damage_mult))
	check.call(
		no_yang_ok
		and bm.hero.crit_rate >= 0.04
		and bool(hit_with_yang["crit"])
		and int(hit_with_yang["damage"]) == expected_crit_dmg
		and int(hit_with_yang["damage"]) > int(hit_with_yang["base_damage"]),
		"meridian_yang_crit_settled",
		"base=%d crit=%d mult=%.2f atb=%.1f" % [int(hit_with_yang["base_damage"]), int(hit_with_yang["damage"]), bm.hero.crit_damage_mult, bm.hero.atb]
	)

	# (4) 冲脉 combo_rate (single-target 45% follow-up) & 大穴 kill_atb_refund (350 ATB once per turn!)
	ms.reset_all_meridians(false)
	bm.restart_battle(true)
	bm.set_simulation_frozen(true)
	bm.apply_hero_growth_stats()
	bm.hero.set_grid_cell(Vector2i(7, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	bm.clear_combat_rng_hooks()
	bm.set_combat_rng_override(0.0)
	bm._begin_hero_turn()
	var s_no_chong := bm.execute_hero_skill(0, Vector2i(8, 5), Vector2i(1, 0), true)
	var hit_no_chong: Dictionary = (s_no_chong["hits"] as Array)[0]
	var no_chong_ok := (absf(bm.hero.combo_rate) < 0.0001 and not bool(hit_no_chong["combo_triggered"]) and int(hit_no_chong["combo_damage"]) == 0)

	open_path(ms, "chong", 4) # 追风：打倒一个人返 350 集气
	bm.restart_battle(true)
	bm.set_simulation_frozen(true)
	bm.apply_hero_growth_stats()
	var d_combo: BattleUnit = bm.dummies[0]
	d_combo.hp = 600
	bm.hero.set_grid_cell(Vector2i(7, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	bm.combat_rng_override = -1.0
	bm.combat_rng_hook = func(kind: String, _a: BattleUnit, _d: BattleUnit) -> float:
		return 0.01 if kind == "combo" else 0.99
	bm._begin_hero_turn()
	var s_combo := bm.execute_hero_skill(0, Vector2i(8, 5), Vector2i(1, 0), true)
	var hit_combo: Dictionary = (s_combo["hits"] as Array)[0]
	var exp_combo_dmg := int(round(float(hit_combo["base_damage"]) * BattleManager.COMBO_FOLLOWUP_MULT))
	var combo_ok := (
		no_chong_ok
		and bm.hero.combo_rate >= 0.08
		and absf(bm.hero.kill_atb_refund - 350.0) < 0.01
		and bool(hit_combo["combo_triggered"])
		and int(hit_combo["combo_damage"]) == exp_combo_dmg
		and int(s_combo["total_damage"]) == int(hit_combo["base_damage"]) + exp_combo_dmg
		and d_combo.hp == 600 - int(s_combo["total_damage"])
	)
	check.call(combo_ok, "meridian_chong_single_combo_45pct_followup_settled", "base=%d combo=%d total=%d" % [int(hit_combo["base_damage"]), int(hit_combo["combo_damage"]), int(s_combo["total_damage"])])

	# Kill ATB refund: killing TWO enemies in ONE AOE turn must refund strictly 350 ATB (once per turn, not 700!)
	bm.clear_combat_rng_hooks()
	bm.set_combat_rng_override(0.99) # No crit
	bm.hero.set_grid_cell(Vector2i(7, 4), true)
	bm.hero.qi = bm.hero.max_qi
	bm.dummies[0].hp = 10
	bm.dummies[1].hp = 10
	bm.dummies[2].hp = 520 # Remains alive so battle continues and _finish_hero_turn applies refund!
	bm._begin_hero_turn()
	var s_double_kill := bm.execute_hero_skill(3, Vector2i(9, 4), Vector2i(1, 0), true)
	check.call(
		bool(s_double_kill["executed"])
		and not bm.dummies[0].is_alive and not bm.dummies[1].is_alive and bm.dummies[2].is_alive
		and absf(float(s_double_kill.get("kill_atb_refund", 0.0)) - 350.0) < 0.01
		and absf(bm.hero.atb - 350.0) < 0.01,
		"meridian_chong_kill_atb_350_once_per_turn_enforced",
		"refund=%.1f hero_atb=%.1f" % [float(s_double_kill.get("kill_atb_refund", 0.0)), bm.hero.atb]
	)
	await MeridianPerksVerify.run(ms, bm, check)
	bm.clear_combat_rng_hooks()
	bm.set_simulation_frozen(false)
	# Restore a Du allocation for Section 12 lock check
	ms.press_node("du", 0)

	# ------------------------------------------------------------------ 12. In-Battle Meridian Reset & Preset Lock Protection
	var du_before_lock := ms.node_level("du", 0)
	var reset_in_battle := ms.reset_all_meridians(main_node.in_battle_mode)
	var preset_in_battle := ms.apply_preset(0, main_node.in_battle_mode)
	var alloc_in_battle := ms.press_node("ren", 0, main_node.in_battle_mode)
	var page_opened := pages.open("meridian") or pages.open("martial")
	check.call(
		not bool(reset_in_battle["ok"]) and str(reset_in_battle["reason"]) == "in_battle_locked"
		and not bool(preset_in_battle["ok"]) and str(preset_in_battle["reason"]) == "in_battle_locked"
		and not bool(alloc_in_battle["ok"]) and str(alloc_in_battle["reason"]) == "in_battle_locked"
		and ms.node_level("du", 0) == du_before_lock
		and not page_opened,
		"in_battle_locks_meridian_reset_alloc_and_preset_switch"
	)
	main_node._exit_battle_immediate()
	await tree.process_frame

	# ------------------------------------------------------------------ 13. K-Key Martial Page Toggle (physical_keycode)
	SaveVerify._press(main_node, KEY_K)
	await _settle(tree)
	check.call(pages.current == "martial" and mp.visible and player.controls_locked, "k_key_physical_keycode_opens_martial_page_and_locks_player")
	SaveVerify._press(main_node, KEY_K)
	check.call(not pages.is_open and not player.controls_locked, "k_key_closes_martial_page_and_unlocks_player")
	SaveVerify._press(main_node, KEY_J)
	check.call(not pages.is_open and player.state == PlayerController.State.SKILL_SLASH, "menu_pages_do_not_intercept_j_when_closed", str(player.state))
	check.call(hud.icon_bar.buttons.has("martial") and hud.icon_bar.buttons.has("quest"), "hud_icon_bar_lists_martial_and_quest", str(hud.icon_bar.buttons.keys()))

	if failures.is_empty():
		print("[MRD_VERIFY_PASS] All %d meridian growth checks passed!" % int(stats["passed"]))
		await tree.process_frame
		tree.quit(0)
	else:
		for f in failures:
			push_error("[MRD_VERIFY_FAIL] " + f)
		print("[MRD_VERIFY_FAIL] %d failures, %d passed" % [failures.size(), int(stats["passed"])])
		await tree.process_frame
		tree.quit(1)


static func _settle(tree: SceneTree) -> void:
	await tree.process_frame
	await tree.process_frame


## 用最少的点数把这一穴点圆满：路上的小穴点一次，大穴前面那一穴点满。点数、心法不够就停下，返回 false
static func open_path(ms: MartialMeridianSystem, mid: String, node: int) -> bool:
	var nds: Array = ms.meridians_by_id[mid]["nodes"]
	var way: Array[int] = [node]
	while int(nds[way[0]]["after"]) >= 0:
		way.push_front(int(nds[way[0]]["after"]))
	for k in range(way.size()):
		var full: bool = way[k] == node or nds[way[k + 1]].has("perk")
		while ms.node_level(mid, way[k]) < (MartialMeridianSystem.NODE_FULL if full else 1):
			if not bool(ms.press_node(mid, way[k])["ok"]):
				return false
	return true
