class_name StaminaVerify
extends RefCounted

## --verify-stamina：精力给轻功用（看板 #111）。战斗里的消耗和回复、上限从哪来、地图疾行、茶水。
## --stamina-shots=<目录>：战斗里的精力条、地图上疾行


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var bm: BattleManager = main_node.get("battle_manager")
	var gs: GameStateStore = main_node.get("game_state")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var player: PlayerController = main_node.get("player")
	var hud: CuihuHUD = main_node.get("hud")
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			stats["passed"] = int(stats["passed"]) + 1
			print("[STAMINA_OK] %s %s" % [label, detail])
		else:
			failures.append(label)
			push_error("[STAMINA_FAIL] %s %s" % [label, detail])

	# 1. 上限：身法、轻功重数、带脉第三穴
	gs.reset_to_new_game(false)
	ms.reset_to_showcase_state(false)
	ms.growth_changed.emit()
	var agi := gs.get_attr_growth_above_base("agility")
	check.call(gs.max_stamina == 100 + 2 * agi and gs.stamina == gs.max_stamina, "cap_counts_agility", "%d %d" % [gs.max_stamina, agi])
	var sid := ms.equipped_in_slot(MartialMeridianSystem.QINGGONG_SLOT)
	var cap := gs.max_stamina
	ms.learned_skill_ranks[sid] = 3
	for _i in range(3):
		ms.allocate_meridian_node("dai")
	check.call(gs.max_stamina == cap + 6 + 20, "cap_grows_with_rank_and_dai", str(gs.max_stamina))
	var base := int(BattleManager.skill_def(sid)["stamina_cost"])
	check.call(ms.stamina_cost(sid, base) == base - 2 and ms.stamina_cost(sid, 6) == 5, "practice_saves_stamina")
	for id: String in ms.skills_for_slot(MartialMeridianSystem.QINGGONG_SLOT):
		var d := BattleManager.skill_def(id)
		check.call(int(d["qi_cost"]) == 0 and int(d["stamina_cost"]) > 0, "qinggong_spends_stamina_only_" + id)

	# 2. 战斗里：满着开打，用一次扣一次，每回合回一点，不够就用不出
	gs.set_flag("tea_stamina", 20)
	main_node.call("_enter_encounter_immediate", "wudang_spar_song") if main_node.has_method("_enter_encounter_immediate") else _enter(main_node, bm)
	bm.apply_hero_growth_stats()
	bm._begin_hero_turn()
	bm._refresh_hud_all()
	var hero := bm.hero
	check.call(hero.stamina == hero.max_stamina and hero.max_stamina == gs.max_stamina + 20, "fight_starts_full_and_tea_helps", "%d/%d" % [hero.stamina, hero.max_stamina])
	check.call(bm.hud.hero_stamina_bar.visible and bm.hud.skill_slots[4].hint_text == "精力 %d" % bm.get_stamina_cost(4), "slot_and_bar_show_stamina", bm.hud.skill_slots[4].hint_text)
	bm.skill_cooldowns.fill(0)
	var qi := hero.qi
	var full := hero.stamina
	var cells := bm.get_skill_range_cells(4, hero.grid_cell)
	bm.execute_hero_skill(4, cells[0], Vector2i.ZERO, true)
	check.call(hero.qi == qi and hero.stamina == full - bm.get_stamina_cost(4), "qinggong_takes_stamina_not_qi", str(hero.stamina))
	bm._begin_hero_turn()
	check.call(hero.stamina == full - bm.get_stamina_cost(4) + BattleManager.STAMINA_PER_TURN, "each_turn_brings_some_back", str(hero.stamina))
	bm.skill_cooldowns.fill(0)
	hero.stamina = 3
	bm._refresh_hud_all()
	check.call(not bm.select_skill(4) and bm.hud.skill_slots[4].hint_text == "精力不足", "too_tired_to_leap")
	hero.qi = 0
	hero.stamina = hero.max_stamina
	check.call(bm.select_skill(4), "leap_works_without_qi")
	main_node.call("_exit_battle_immediate")
	check.call(not gs.has_flag("tea_stamina"), "tea_lasts_one_fight")

	# 3. 地图疾行：快六成，耗精力，耗空了退回跑步，歇一会儿回满；不会轻功就没有
	var swift := player.swift_step
	player.use_forced_input = true
	player.controls_locked = false
	(main_node.get("world_router") as WorldRouter).travel_to("S05_wudang_mountain", "default", true)
	var spot := player.position + Vector3(-2.2, 0.0, 0.0) # 正中往左一点，向右跑不撞栏杆
	gs.stamina = gs.max_stamina
	var run_d := await _dash(player, swift, spot, false)
	var dash_d := await _dash(player, swift, spot, true)
	check.call(dash_d > run_d * 1.45 and dash_d < run_d * 1.75, "dash_is_faster", "%.2f %.2f" % [run_d, dash_d])
	check.call(gs.stamina < gs.max_stamina and (hud.bars["stamina"] as InkStatBar).value == gs.stamina, "dash_costs_stamina", str(gs.stamina))
	gs.stamina = 1
	player.forced_input = Vector2.RIGHT
	swift.forced = true
	for _i in range(20):
		await tree.physics_frame
	check.call(gs.stamina == 0 and not swift.active, "empty_falls_back_to_run")
	swift.forced = false
	player.forced_input = Vector2.ZERO
	for _i in range(150):
		await tree.physics_frame
	check.call(gs.stamina >= 10, "rest_brings_it_back", str(gs.stamina))
	ms.learned_skill_ranks.erase(sid)
	for id: String in ms.skills_for_slot(4):
		ms.learned_skill_ranks.erase(id)
	ms._tidy_loadout()
	gs.stamina = gs.max_stamina
	swift.forced = true
	player.forced_input = Vector2.RIGHT
	for _i in range(5):
		await tree.physics_frame
	check.call(not swift.active, "needs_a_qinggong")
	swift.forced = false
	player.use_forced_input = false

	if failures.is_empty():
		print("[STAMINA_VERIFY_PASS] All %d stamina checks passed!" % int(stats["passed"]))
	else:
		print("[STAMINA_VERIFY_FAIL] %s" % ", ".join(failures))
	tree.quit(0 if failures.is_empty() else 1)


static func _enter(main_node: Node, bm: BattleManager) -> void:
	bm.set_encounter("wudang_spar_song")
	main_node.call("_enter_battle_immediate", true)


## 同一条路跑 24 帧，看走了多远
static func _dash(player: PlayerController, swift: SwiftStep, spot: Vector3, on: bool) -> float:
	player.set_pose(spot, 2, 0)
	player.forced_sprint = true
	player.forced_input = Vector2.RIGHT
	swift.forced = on
	await player.get_tree().physics_frame
	await player.get_tree().physics_frame
	var from := player.position
	for _i in range(24):
		await player.get_tree().physics_frame
	var d := player.position.distance_to(from)
	player.forced_input = Vector2.ZERO
	player.forced_sprint = false
	swift.forced = false
	await player.get_tree().physics_frame
	return d


static func capture(main_node: Node, dir: String) -> void:
	var tree := main_node.get_tree()
	var gs: GameStateStore = main_node.get("game_state")
	var bm: BattleManager = main_node.get("battle_manager")
	var player: PlayerController = main_node.get("player")
	(main_node.get("martial_meridian_system") as MartialMeridianSystem).reset_to_showcase_state()
	await tree.create_timer(1.0).timeout
	player.use_forced_input = true
	(main_node.get("world_router") as WorldRouter).travel_to("S05_wudang_mountain", "default", true)
	await tree.create_timer(1.0).timeout
	player.set_pose(player.position + Vector3(-2.2, 0.0, 0.0), 2, 0)
	gs.stamina = 70
	player.forced_sprint = true
	player.forced_input = Vector2.RIGHT
	player.swift_step.forced = true
	for _i in range(22):
		await tree.physics_frame
	await RenderingServer.frame_post_draw
	main_node.get_viewport().get_texture().get_image().save_png(dir + "/stamina-1-dash.png")
	player.swift_step.forced = false
	player.forced_input = Vector2.ZERO
	_enter(main_node, bm)
	bm.apply_hero_growth_stats()
	bm._begin_hero_turn()
	bm.hero.stamina = 74
	bm.hovered_cell = Vector2i(8, 5)
	bm.select_skill(4)
	bm._refresh_hud_all()
	await WardVerify._shot(tree, dir + "/stamina-2-battle.png", 1.0)
	tree.quit(0)
