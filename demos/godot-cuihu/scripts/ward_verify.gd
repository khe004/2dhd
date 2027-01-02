class_name WardVerify
extends RefCounted

## 护体、摧破和贴身走位门禁（看板 #103，规则在 ward.gd）

const SIM_FIGHTS := 8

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
			print("[WARD_OK] %s %s" % [label, detail])
		else:
			failures.append(label)
			push_error("[WARD_FAIL] %s %s" % [label, detail])
	_bm.use_prototype_hero_stats = false
	_bm.set_combat_rng_override(0.99) # 不出暴击、闪避、追击

	# 1. 内力：品级定底子，十重翻倍；最高的一脉加归元八成，不是求和
	check.call(is_equal_approx(Ward.art_neili("fan", 1, 1.0), 20.0) and is_equal_approx(Ward.art_neili("zongshi", 10, 1.0), 140.0) and is_equal_approx(Ward.art_neili("shang", 1, Ward.SUB_WEIGHT), 24.0), "neili_from_tier_and_rank")
	var t := Ward.total_neili({"chunyang": 40.0, "xuanyin": 24.0, "guiyuan": 12.0})
	check.call(int(t["value"]) == 50 and t["vein"] == "chunyang", "highest_vein_plus_mixed", str(t))
	check.call(int(Ward.total_neili({"guiyuan": 20.0})["value"]) == 16 and int(Ward.total_neili({})["value"]) == Ward.MIN_NEILI, "beginner_and_empty")
	gs.reset_to_new_game(false)
	ms.reset_to_showcase_state(false)
	var s := ms.compute_derived_stats(gs)
	check.call(int(s["neili"]) == 50, "showcase_hero_neili", str(s["neili"]))

	# 2. 每招都有摧破系数，每个对手都有内力和护体
	var no_coeff: Array[String] = []
	for sk: Dictionary in BattleManager.SKILLS + BattleManager.WUDANG_SKILLS.values() + JianghuArts.SKILLS.values() + [BattleManager.BARE_FIST]:
		if float(sk["mult"]) > 0.0 and not Ward.BREAK_COEFF.has(sk["id"]):
			no_coeff.append(str(sk["id"]))
	check.call(no_coeff.is_empty(), "every_attack_has_break_coeff", str(no_coeff))
	var bare: Array[String] = []
	var encs: Dictionary = EnemyAI.load_data()["encounters"]
	for eid: String in encs:
		for u: Dictionary in (encs[eid] as Dictionary).get("units", []):
			if int(u.get("neili", 0)) <= 0 or int(u.get("ward", 0)) <= 0:
				bare.append(str(u["id"]))
	check.call(bare.is_empty(), "every_enemy_has_ward", str(bare))

	# 3. 没破三成，正好破全额，破体中全额
	_enter("wudang_spar_song")
	var hero := _bm.hero
	var foe := _bm.dummies[0]
	foe.front_art = "" # 只看护体，内伤在 --verify-inner-injury 里查
	check.call(hero.max_ward == 50 and hero.ward == 50 and foe.max_ward == 48 and foe.ward == 48, "wards_full_at_start", "%d %d" % [hero.ward, foe.ward])
	_face(foe)
	var est := _bm.estimate_damage(hero, foe, 0, hero.grid_cell)
	check.call(est["ward"] == "held" and int(est["damage"]) == maxi(1, roundi(int(est["raw"]) * 0.3)), "held_hit_deals_30pct", "%d -> %d" % [est["raw"], est["damage"]])
	var hp := foe.hp
	var power := int(est["break_power"])
	_bm.execute_hero_skill(0, foe.grid_cell, Vector2i(1, 0), true)
	check.call(hp - foe.hp == int(est["damage"]) and foe.ward == 48 - power and foe.ward_shown == foe.ward, "real_hit_matches_preview", "掉血 %d 护体 %d" % [hp - foe.hp, foe.ward])
	foe.ward = power
	_face(foe)
	est = _bm.estimate_damage(hero, foe, 0, hero.grid_cell)
	hp = foe.hp
	_bm.execute_hero_skill(0, foe.grid_cell, Vector2i(1, 0), true)
	check.call(est["ward"] == "break" and hp - foe.hp == int(est["raw"]) and foe.ward == 0 and foe.ward_broken == 2, "breaking_hit_deals_full")
	_face(foe)
	est = _bm.estimate_damage(hero, foe, 0, hero.grid_cell)
	check.call(est["ward"] == "broken" and est["damage"] == est["raw"], "broken_target_takes_full")

	# 4. 破体撑过自己两个回合，再从三成聚起；平时每回合回一成
	Ward.end_turn(foe)
	var mid := foe.ward_broken
	Ward.end_turn(foe)
	check.call(mid == 1 and foe.ward_broken == 0 and foe.ward == 14, "broken_two_own_turns_then_30pct", str(foe.ward))
	Ward.end_turn(foe)
	check.call(foe.ward == 19, "regen_10pct", str(foe.ward))
	for i in range(20):
		Ward.end_turn(foe)
	check.call(foe.ward == foe.max_ward, "regen_stops_at_max")
	foe.ward_broken = 2
	foe.stun_turns = 1
	await _bm._execute_bandit_turn(foe, true)
	check.call(foe.ward_broken == 1, "skipped_turn_still_counts")
	foe.ward_broken = 2
	foe.stun_turns = 0
	await _bm._execute_bandit_turn(foe, true)
	check.call(foe.ward_broken == 1, "full_turn_counts_once")
	Ward.setup(foe, 48, 48)
	foe.mianjin = 2
	foe.mianjin_turns = 1
	hp = foe.hp
	_bm._tick_ailments(foe, true)
	check.call(hp - foe.hp == roundi(hero.atk * BattleManager.MIANJIN_MULT * 2) and foe.ward == 48, "mianjin_ignores_ward")
	Ward.setup(hero, 50, 50)
	hero.ward = 10
	_bm._begin_hero_turn()
	_bm.action_rest()
	check.call(hero.ward == 23, "hero_regens_after_own_turn", str(hero.ward))
	_leave()

	# 5. 敌人打主角是同一套
	_enter("wudang_spar_song")
	foe = _bm.dummies[0]
	_face(foe)
	hero.set_facing_dir(Vector2i(1, 0))
	var sid := str(foe.enemy_skill_ids[0])
	var raw := int(EnemyAI.estimate_enemy_damage(foe, hero, sid, foe.grid_cell)["damage"])
	var ep := Ward.enemy_power(foe, EnemyAI.get_skill(sid))
	hero.front_art = "" # 只看护体，不算内伤
	Ward.setup(hero, 50, 100) # 放厚一点，保证这一下打不破
	var res := {}
	_bm._resolve_bandit_hit(foe, _bm.hero, sid, EnemyAI.get_skill(sid), Vector2i(-1, 0), res)
	check.call(int(res["damage"]) == roundi(raw * 0.3) and hero.ward == 100 - ep, "enemy_hit_held_by_hero_ward", "%d -> %d" % [raw, res["damage"]])
	hero.ward = 1
	_bm._resolve_bandit_hit(foe, _bm.hero, sid, EnemyAI.get_skill(sid), Vector2i(-1, 0), res)
	check.call(hero.ward_broken == 2 and int(res["damage"]) >= raw, "enemy_breaks_hero")
	_leave()

	# 6. 多段招式：打破那一击的几段加起来是全额，护体条等第一段打到才碎
	ms.equip_skill("cuihu_sweep")
	_enter("wudang_spar_song")
	foe = _bm.dummies[0]
	foe.ward = 1
	foe.ward_shown = 1
	foe.max_hp = 99999
	foe.hp = 99999
	_face(foe)
	est = _bm.estimate_damage(hero, foe, 2, hero.grid_cell)
	_bm.execute_hero_skill(2, foe.grid_cell, Vector2i(1, 0), false)
	var early := false
	var since := Time.get_ticks_msec()
	while _bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - since < 15000:
		if foe.hp == 99999 and foe.ward_shown == 0:
			early = true
		await tree.process_frame
	check.call(99999 - foe.hp == int(est["raw"]) and not early and foe.ward_shown == 0, "multi_part_break_full_total", "%d / %d" % [99999 - foe.hp, est["raw"]])
	_leave()

	# 7. 追击接着算：先把护体磨掉，没破只有三成
	_enter("wudang_spar_song")
	foe = _bm.dummies[0]
	foe.front_art = ""
	_face(foe)
	hero.combo_rate = 1.0
	_bm.set_combat_rng_override(0.0)
	hero.crit_rate = 0.0
	foe.dodge_rate = 0.0
	var before := foe.ward
	var r := _bm.execute_hero_skill(0, foe.grid_cell, Vector2i(1, 0), true)
	_bm.set_combat_rng_override(0.99)
	var hit: Dictionary = (r["hits"] as Array)[0]
	var p0 := Ward.skill_power(hero, str(_bm.skills[0]["id"]))
	check.call(bool(hit["combo_triggered"]) and before - foe.ward == p0 + roundi(p0 * BattleManager.COMBO_FOLLOWUP_MULT) and int(hit["combo_damage"]) == roundi(roundi(int(hit["base_damage"]) * BattleManager.COMBO_FOLLOWUP_MULT) * 0.3), "combo_also_checks_ward", str(hit["combo_damage"]))
	_leave()

	# 8. 喽啰：武当弟子的普攻一下就破，伤害不打折
	ms.reset_to_starter_state(false)
	ms.learn_internal_art("art_tuna_basic")
	ms.learn_skill("basic_thrust")
	for row: Array in [["cuihu_scout", false], ["wudang_spar_array", true], ["wudang_ferry_thugs", true]]:
		if row[1]:
			ms.learn_internal_art("art_wudang_chunyang")
			ms.set_primary_internal("art_wudang_chunyang", false)
		_enter(str(row[0]))
		var states: Array = _bm.dummies.map(func(u: BattleUnit) -> String: return str(_bm.estimate_damage(hero, u, 0, hero.grid_cell)["ward"]))
		check.call(states.all(func(x: String) -> bool: return x == "break"), "small_fry_break_in_one_hit_" + str(row[0]), "内力 %d" % hero.neili)
		_leave()

	# 9. 木桩和原型数值没有护体
	ms.reset_to_showcase_state(false)
	_enter(BattleManager.ENCOUNTER_TRAINING)
	check.call(_bm.dummies.all(func(u: BattleUnit) -> bool: return u.max_ward == 0) and _bm.estimate_damage(hero, _bm.dummies[0], 0, hero.grid_cell)["ward"] == "none" and _bm.get_pressed_cells(hero).is_empty(), "wooden_dummies_have_no_ward_and_do_not_block")
	_leave()

	_bm.use_prototype_hero_stats = true
	_enter(BattleManager.ENCOUNTER_BANDITS)
	_face(_bm.dummies[0])
	check.call(_bm.all_units.all(func(u: BattleUnit) -> bool: return u.max_ward == 0) and _bm.get_pressed_cells(hero).is_empty() and _bm.get_pressed_cells(_bm.dummies[0]).is_empty(), "prototype_stats_have_no_ward_and_do_not_block")
	_leave()
	_bm.use_prototype_hero_stats = false
	var regen := float(ms.compute_derived_stats(gs)["ward_regen"])
	gs.free_attr_alloc["constitution"] = int(gs.free_attr_alloc.get("constitution", 0)) + 10
	check.call(is_equal_approx(float(ms.compute_derived_stats(gs)["ward_regen"]) - regen, 0.05), "constitution_speeds_regen", "%.3f" % regen)
	gs.reset_to_new_game(false)
	ms.reset_to_showcase_state(false)

	# 10. 走位：正面绕不到背后，轻功和破体才行；敌人绕主角也一样
	_enter("wudang_spar_song")
	foe = _bm.dummies[0]
	foe.set_grid_cell(Vector2i(8, 5), true)
	foe.set_facing_dir(Vector2i(-1, 0))
	for gap in range(1, 4):
		hero.set_grid_cell(Vector2i(8 - gap, 5), true)
		_bm._begin_hero_turn()
		check.call(not _bm.reachable_cells.has(Vector2i(9, 5)) and (gap > 2 or _bm.reachable_cells.has(Vector2i(7, 4))), "cannot_walk_behind_from_gap_%d" % gap)
	hero.set_grid_cell(Vector2i(7, 5), true)
	_bm._begin_hero_turn()
	check.call(_bm.reachable_cells.has(Vector2i(7, 4)) and _bm.reachable_cells.has(Vector2i(8, 4)) and _bm.reachable_cells.has(Vector2i(6, 5)) and not _bm.reachable_cells.has(Vector2i(5, 4)), "can_still_reach_the_side_and_step_back", str(_bm.reachable_cells.size()))
	# 每个能到的格子都找得到路，总花费不超过行动力
	var bad: Array[Vector2i] = []
	var pressed := _bm.get_pressed_cells(hero)
	for c in _bm.reachable_cells:
		var path := _bm.grid.find_astar_path(hero.grid_cell, c, _bm.get_occupied_cells(hero), hero.get_effective_move_range(), pressed)
		var cost := 0
		var at := hero.grid_cell
		for step in path:
			cost += BattleGrid.PRESSED_COST if pressed.has(at) else 1
			at = step
		if path.is_empty() or at != c or cost > hero.get_effective_move_range():
			bad.append(c)
	check.call(bad.is_empty(), "paths_match_reach", str(bad))
	var qg := _bm.execute_hero_skill(4, Vector2i(9, 5), Vector2i.ZERO, true)
	check.call(bool(qg["executed"]) and hero.grid_cell == Vector2i(9, 5), "qinggong_gets_behind")
	hero.set_grid_cell(Vector2i(7, 5), true)
	foe.ward = 0
	foe.ward_broken = 2
	_bm._begin_hero_turn()
	check.call(_bm.reachable_cells.has(Vector2i(9, 5)), "broken_enemy_does_not_block")
	Ward.setup(foe, 48, 48)
	foe.base_move = 4
	hero.set_grid_cell(Vector2i(4, 5), true)
	foe.set_grid_cell(Vector2i(5, 5), true)
	var fr := _bm.grid.compute_reachable_cells(foe.grid_cell, 4, _bm.get_occupied_cells(foe), _bm.get_pressed_cells(foe))
	check.call(not fr.has(Vector2i(3, 5)) and fr.has(Vector2i(4, 4)), "enemy_cannot_walk_behind_hero")
	_leave()

	# 11. 界面：选招写能不能破，竖幅写护体
	_enter("wudang_spar_song")
	foe = _bm.dummies[0]
	_face(foe)
	_bm.hovered_cell = foe.grid_cell
	_bm.select_skill(0)
	var ov := _bm.hud.overhead_layer
	check.call(ov.hits[foe.unit_id]["ward"] == "held" and _bm.hud.enemy_panel.get_text().contains("护体") and _bm.hud.skill_panel.get_text().contains("摧破"), "preview_and_scrolls_show_ward")
	Ward.strike(foe, 999, 1)
	foe.apply_damage(1, false, hero.position)
	_bm._refresh_hover_feedback()
	check.call(ov.ward_fx[foe.unit_id]["event"] == "break" and _bm.hud.enemy_panel.get_text().contains("破体 2"), "break_shows_on_both")
	_bm.restart_battle(true)
	check.call(ov.ward_fx.is_empty(), "restart_clears_ward_fx")
	_leave()

	# 12. 模拟对战：每场都打得赢，也不会没完没了（暴击、闪避放开）
	_bm.set_combat_rng_override(-1.0)
	ms.reset_to_showcase_state(false)
	NewbieVerify._bm = _bm
	for eid: String in encs:
		if not _bm.is_table_encounter(eid):
			continue
		var wins := 0
		var rounds := 0
		var hp_left := 0
		for i in range(SIM_FIGHTS):
			_enter(eid)
			_bm.phase = BattleManager.Phase.ATB_TICK
			NewbieVerify._shuffle_opening(2000 + i)
			if NewbieVerify._simulate():
				wins += 1
				hp_left += roundi(100.0 * hero.hp / hero.max_hp)
			rounds += _bm.round_number
			_leave()
		check.call(wins > 0 and rounds / SIM_FIGHTS <= 25, "sim_" + eid, "%d/%d 胜，平均 %.1f 回合，赢时剩 %d%% 气血" % [wins, SIM_FIGHTS, float(rounds) / SIM_FIGHTS, hp_left / maxi(1, wins)])

	if failures.is_empty():
		print("[WARD_VERIFY_PASS] All %d ward checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		print("[WARD_VERIFY_FAIL] %s" % ", ".join(failures))
		tree.quit(1)


static func _enter(eid: String) -> void:
	_bm.set_encounter(eid)
	_main.call("_enter_battle_immediate", true)
	_bm.set_simulation_frozen(true)


static func _leave() -> void:
	_main.call("_exit_battle_immediate")


## 主角站到对手正面，开始主角的回合，冷却清空
static func _face(foe: BattleUnit) -> void:
	_bm.hero.set_grid_cell(Vector2i(7, 5), true)
	foe.set_grid_cell(Vector2i(8, 5), true)
	foe.set_facing_dir(Vector2i(-1, 0))
	_bm._begin_hero_turn()
	_bm.skill_cooldowns.fill(0)


## 实机截图：--ward-shots=<目录>
static func capture(main_node: Node, dir: String) -> void:
	var tree := main_node.get_tree()
	_main = main_node
	_bm = main_node.get("battle_manager")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	ms.reset_to_showcase_state(false)
	(main_node.get("game_state") as GameStateStore).receive_practice_sword()
	ms.equip_skill("iron_palm")
	_bm.set_combat_rng_override(0.99)
	_enter(BattleManager.ENCOUNTER_BANDITS)
	for i in range(3): # 按大典时的强度摆，三种状态都看得到
		Ward.setup(_bm.dummies[i], 48, [48, 13, 48][i])
		_bm.dummies[i].set_grid_cell([Vector2i(8, 5), Vector2i(9, 4), Vector2i(9, 6)][i], true)
		_bm.dummies[i].set_facing_dir(Vector2i(-1, 0))
	_bm.dummies[2].ward = 0
	_bm.dummies[2].ward_broken = 2
	_bm.dummies[2].ward_shown = 0
	_bm.hero.set_grid_cell(Vector2i(7, 5), true)
	_bm._begin_hero_turn()
	_bm.skill_cooldowns.fill(0)
	_bm.hovered_cell = _bm.dummies[0].grid_cell
	_bm._refresh_hover_feedback()
	await _shot(tree, dir + "/ward-1-turn.png", 1.0)
	ms.equip_skill("cuihu_sweep")
	_bm._sync_loadout()
	_bm.select_skill(2)
	await _shot(tree, dir + "/ward-2-preview.png", 0.6)
	_bm.cancel_skill_selection()
	_bm.hovered_cell = BattleGrid.INVALID_CELL
	_bm.set_simulation_frozen(false)
	_bm.dummies[0].ward = 10
	_bm.dummies[0].ward_shown = 10
	_bm.execute_hero_skill(0, Vector2i(8, 5), Vector2i(1, 0), false)
	var foe := _bm.dummies[0]
	while foe.ward_shown == 10 and _bm.phase == BattleManager.Phase.ANIMATING:
		await tree.process_frame
	await _shot(tree, dir + "/ward-3-break.png", 0.02)
	tree.quit(0)


static func _shot(tree: SceneTree, path: String, wait: float) -> void:
	await tree.create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(path)
