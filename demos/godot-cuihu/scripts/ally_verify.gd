class_name AllyVerify
extends RefCounted
## --verify-ally：战斗里自己行动的友方（赵镖头）和站在场边指点的人（周铁拳）

const FIGHTS := 24

static var _bm: BattleManager


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[ALLY_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[ALLY_FAIL] %s %s" % [label, detail])
	NewbieVerify._bind(main_node)
	_bm = main_node.get("battle_manager")
	var nv: NewbieVillage = main_node.get("newbie_village")
	NewbieVerify._fresh(main_node.get("game_state"), main_node.get("martial_meridian_system"))
	nv.grant_basics()

	# ---------- 1. 阵营
	NewbieVerify._enter(BattleManager.ENCOUNTER_BANDITS)
	var hero := _bm.hero
	var zhao: BattleUnit = _bm.allies[0]
	var boss: BattleUnit = _bm.dummies[0]
	check.call(_bm.allies.size() == 1 and zhao.is_friend() and not zhao.is_player and zhao.grid_cell.x > boss.grid_cell.x and hero.grid_cell.x < boss.grid_cell.x, "zhao_stands_behind_the_bandits", str(zhao.grid_cell))
	check.call(zhao.max_ward > 0 and _bm.get_foes(zhao).size() == 3 and _bm.get_foes(boss) == [hero, zhao], "sides_are_right")
	var bare: Array[String] = [] # 上场的人都得有自己的架势，不能拿平时站着的图顶
	for enc: Dictionary in (EnemyAI.load_data()["encounters"] as Dictionary).values():
		for u: Dictionary in enc.get("units", []) + enc.get("allies", []):
			var who := str(u.get("sprite", ""))
			if who.begins_with("npc_") and not BattleUnit.has_own_combat_sheet(who):
				bare.append(who)
	check.call(bare.is_empty(), "every_fighter_has_a_stance", str(bare))
	_bm._refresh_hud_all()
	var ids := _bm.hud.turn_order_bar.entries.filter(func(e: Dictionary) -> bool: return bool(e["is_player"])).map(func(e: Dictionary) -> String: return str(e["id"]))
	check.call(ids.has("ally_zhao") and ids.has("hero"), "zhao_in_turn_bar_as_friend", str(ids))

	# ---------- 2. 飞镖：打直线上头一个人，太近不扔，有人挡着就打不到后面
	var sk := EnemyAI.get_skill("escort_dart")
	var at := Vector2i(12, 5)
	check.call(EnemyAI.throw_cells(sk, at, Vector2i(-1, 0), {Vector2i(9, 5): boss}) == [Vector2i(9, 5)], "dart_reaches_down_the_line")
	check.call(EnemyAI.throw_cells(sk, at, Vector2i(-1, 0), {Vector2i(9, 5): boss, Vector2i(10, 5): hero}) == [Vector2i(10, 5)], "dart_stops_at_the_first_body")
	check.call(EnemyAI.throw_cells(sk, at, Vector2i(-1, 0), {Vector2i(11, 5): boss, Vector2i(9, 5): boss}).is_empty() and EnemyAI.throw_cells(sk, at, Vector2i(-1, 0), {Vector2i(7, 5): boss}).is_empty(), "dart_not_too_near_or_far")

	# ---------- 3. 他自己出手，从背后打；打的是敌人，不会伤到主角
	var hero_hp := hero.hp
	var r: Dictionary = await _bm._execute_bandit_turn(zhao, true)
	var plan: Dictionary = r["plan"]
	check.call(str(plan["skill_id"]) == "escort_dart" and not (plan["target"] as BattleUnit).is_friend() and str(r["relation"]) == "BACK" and hero.hp == hero_hp, "zhao_opens_with_a_dart_in_the_back", "%s %s %d" % [plan["target"].unit_name, r["relation"], r["damage"]])
	check.call(zhao.atb == 0.0 and _bm.phase == BattleManager.Phase.ATB_TICK, "turn_passes_on")

	# ---------- 4. 敌人也会打他；贴身的规矩对他一样；主角的招不误伤他
	boss.set_grid_cell(Vector2i(12, 5), true)
	zhao.set_grid_cell(Vector2i(13, 5), true)
	var bp := EnemyAI.plan_turn(boss, _bm)
	check.call(bp["target"] == zhao and str(bp["skill_id"]) != "", "bandits_turn_on_zhao_when_near", str(bp["skill_id"]))
	check.call(_bm.get_pressed_cells(zhao).has(zhao.grid_cell) and _bm.get_pressed_cells(boss).has(boss.grid_cell) and not _bm.get_pressed_cells(hero).has(zhao.grid_cell + Vector2i(0, 1)), "press_rule_by_side")
	hero.set_grid_cell(Vector2i(13, 4), true)
	var zhao_hp := zhao.hp
	_bm.phase = BattleManager.Phase.ATB_TICK
	_bm._begin_hero_turn()
	_bm.execute_hero_skill(0, zhao.grid_cell, Vector2i(0, 1), true)
	check.call(zhao.hp == zhao_hp and zhao.ward == zhao.max_ward, "hero_cannot_hurt_zhao")

	# ---------- 5. 他倒下仗还在打，主角倒下才算输；重开时他回来
	zhao.apply_damage(9999, true, boss.position)
	check.call(not zhao.is_alive and not _bm._check_battle_end() and _bm.get_foes(boss) == [hero], "zhao_down_is_not_defeat")
	_bm.restart_battle(true)
	_bm.set_simulation_frozen(true)
	check.call(zhao.is_alive and zhao.is_ally and zhao.hp == zhao.max_hp and zhao.visible and zhao.grid_cell == Vector2i(13, 5), "restart_brings_him_back")
	NewbieVerify._leave()
	check.call(_bm.allies.is_empty() and _bm.all_units.size() == 4, "no_ally_in_other_fights")

	await _coach_checks(main_node, check)
	await _loose_ends(main_node, check)

	# ---------- 6. 会基础功夫的新手：有他帮忙打得过，一个人基本打不过
	var pair := _fights(true)
	var solo := _fights(false)
	check.call(int(pair[0]) >= FIGHTS - 3, "wins_with_zhao", str(pair))
	check.call(int(solo[0]) <= FIGHTS / 2, "hard_without_zhao", str(solo))

	if fails.is_empty():
		print("[ALLY_VERIFY_PASS] All %d ally checks passed!" % passed[0])
	else:
		print("[ALLY_VERIFY_FAIL] %d failed: %s" % [fails.size(), fails])
	tree.quit(0 if fails.is_empty() else 1)


## 打 FIGHTS 场，返回 [赢几场, 赢时主角平均剩的气血, 赢时赵镖头还站着几场, 平均回合数]
static func _fights(with_zhao: bool) -> Array:
	var wins := 0
	var left := 0
	var standing := 0
	var rounds := 0
	for i in range(FIGHTS):
		NewbieVerify._enter(BattleManager.ENCOUNTER_BANDITS)
		NewbieVerify._shuffle_opening(3000 + i)
		if not with_zhao:
			_bm.allies[0].is_alive = false
		if NewbieVerify._simulate():
			wins += 1
			left += _bm.hero.hp
			standing += 1 if _bm.allies[0].is_alive else 0
		rounds += _bm.round_number
		NewbieVerify._leave()
	return [wins, left / maxi(1, wins), standing, rounds / FIGHTS]


## 一招扫到两个人各算各的；飞镖飞到一半重开，什么都不留
static func _loose_ends(main_node: Node, check: Callable) -> void:
	var tree := main_node.get_tree()
	NewbieVerify._enter(BattleManager.ENCOUNTER_BANDITS)
	var hero := _bm.hero
	var zhao: BattleUnit = _bm.allies[0]
	var boss: BattleUnit = _bm.dummies[0]
	check.call(zhao.vein == "jingang", "zhao_has_a_vein")
	var slash := EnemyAI.get_skill("bandit_slash")
	var own_vein := boss.vein
	boss.vein = "chunyang" # 火克金
	check.call(absf(Ward.enemy_power(boss, slash, zhao) - Ward.enemy_power(boss, slash) * 1.5) <= 1.0, "countering_zhao_breaks_faster")
	boss.vein = own_vein
	for d in _bm.dummies.slice(1):
		d.is_alive = false
	hero.set_grid_cell(Vector2i(1, 5), true)
	zhao.set_grid_cell(Vector2i(1, 6), true)
	boss.set_grid_cell(Vector2i(4, 5), true)
	boss.front_art = "" # 不运功，只看这一招
	boss.enemy_skill_ids = ["tiger_leap_slam"] as Array[String]
	var hp := [hero.hp + hero.ward, zhao.hp + zhao.ward]
	var r: Dictionary = await _bm._execute_bandit_turn(boss, true)
	var one: BattleUnit = r["plan"]["target"]
	check.call(hero.hp + hero.ward < hp[0] and zhao.hp + zhao.ward < hp[1], "leap_hits_both", "%s %s" % [r["plan"]["skill_id"], one.unit_name])
	check.call(not (bool(r.get("knockback", false)) and bool(r.get("blocked", false))), "result_is_about_one_target")
	check.call(_bm.enemy_target == null, "target_forgotten_after_turn")
	# 切磋的对手锁着一点血：友方打他也打不死，锁也不会被打掉
	boss.min_hp = 1
	boss.hp = 5
	_bm._resolve_bandit_hit(zhao, boss, "escort_blade", EnemyAI.get_skill("escort_blade"), Vector2i(-1, 0), {})
	_bm._resolve_bandit_hit(zhao, boss, "escort_blade", EnemyAI.get_skill("escort_blade"), Vector2i(-1, 0), {})
	check.call(boss.is_alive and boss.hp == 1 and boss.min_hp == 1, "ally_respects_sparring_floor", "%d %d" % [boss.hp, boss.min_hp])
	_bm.restart_battle(false)
	_bm.phase = BattleManager.Phase.ATB_TICK
	_bm._execute_bandit_turn(_bm.allies[0], false)
	for i in range(600):
		if _bm.fx_root.get_node_or_null("ThrownDart") != null:
			break
		await tree.process_frame
	var flying := _bm.fx_root.get_node_or_null("ThrownDart") != null
	NewbieVerify._leave()
	await tree.process_frame
	await tree.process_frame
	check.call(flying and _bm.fx_root.get_node_or_null("ThrownDart") == null and _bm.enemy_target == null, "dart_gone_when_leaving", str(flying))


## 周铁拳：先叫运功，再喊对手扭头、亮出背后那一格；绕过去打中就夸一句
static func _coach_checks(main_node: Node, check: Callable) -> void:
	var tree := main_node.get_tree()
	var coach: BattleCoach = main_node.get("battle_coach")
	check.call(coach.person == null, "no_coach_in_other_fights")
	NewbieVerify._enter(NewbieVillage.ENC_SCOUT)
	var hero := _bm.hero
	var scout: BattleUnit = _bm.dummies[0]
	check.call(coach.person != null and not _bm.all_units.has(coach.person) and not BattleStage.is_in_bounds(coach.person.grid_cell), "zhou_stands_off_the_board")
	_bm.phase = BattleManager.Phase.ATB_TICK
	_bm._begin_hero_turn()
	check.call(_line(coach) == "breathe" and coach.back_cell == BattleGrid.INVALID_CELL, "first_he_says_breathe", _line(coach))
	_bm.execute_hero_skill(5, hero.grid_cell, Vector2i.ZERO, true)
	check.call(_line(coach) == "breathed" and hero.get_damage_boost_mult() > 1.0, "breath_makes_the_sword_heavier")
	scout.set_grid_cell(hero.grid_cell + Vector2i(1, 0), true)
	scout.set_facing_dir(Vector2i(-1, 0))
	_bm._begin_hero_turn()
	var spot := coach.back_cell
	check.call(_line(coach) == "flank" and _bm.reachable_cells.has(spot), "then_he_opens_the_back", "%s %s" % [_line(coach), spot])
	check.call(str(BattleUnit.compute_attack_relation(spot, scout.grid_cell, scout.facing_dir)["type"]) == "BACK", "lit_cell_is_really_behind")
	var from_front := int(_bm.estimate_damage(hero, scout, 0, scout.grid_cell + scout.facing_dir)["damage"])
	_bm.execute_hero_move(spot, true)
	check.call(_line(coach) == "flank" and is_instance_valid(coach._spot), "still_told_after_moving")
	_bm.execute_hero_skill(0, scout.grid_cell, scout.grid_cell - spot, true)
	var hits: Array = _bm.last_skill_summary["hits"]
	check.call(_line(coach) == "back" and int(hits[0]["damage"]) > from_front, "back_hit_is_praised", "%d > %d" % [hits[0]["damage"], from_front])
	# 已经站在背后：不再喊、不亮脚下
	coach._taught_back = false
	_bm._begin_hero_turn()
	check.call(_line(coach) == "there" and coach.back_cell == BattleGrid.INVALID_CELL, "already_behind_just_strike", _line(coach))
	# 有的招式不写 dodged；打中好几个时按最好的那一下说
	_bm.last_skill_summary = {"skill_id": "cuihu_sweep", "hits": [{"relation": "BACK"}, {"relation": "FRONT"}]}
	coach._on_hero_done()
	check.call(_line(coach) == "back" and coach._taught_back, "best_hit_counts")
	_bm._begin_hero_turn()
	check.call(_line(coach) == "" and coach.back_cell == BattleGrid.INVALID_CELL, "lesson_ends_there")
	for key: String in (coach._cfg["lines"] as Dictionary):
		for part: String in coach._cfg["lines"][key]:
			check.call(part.length() <= 24, "coach_line_fits_" + key, part)
	# 头一回合没运功，下一回合再提一次，之后不唠叨
	_bm.restart_battle(true)
	var asked: Array[String] = []
	for i in range(3):
		asked.append(_line(coach))
		_bm.phase = BattleManager.Phase.ATB_TICK
		_bm._begin_hero_turn()
	check.call(asked[0] == "breathe" and asked[1] == "breathe" and asked[2] != "breathe", "asks_twice_at_most", str(asked))
	NewbieVerify._leave()
	check.call(coach.person == null and coach.bubble == null, "coach_leaves_with_the_battle")


static func _line(coach: BattleCoach) -> String:
	return str(coach.bubble.get_meta("line", "")) if coach.bubble != null else "?"


## --capture-ally=<png>,<zhao|dart|breathe|flank|back>
static func capture(main_node: Node, out_path: String, view: String) -> void:
	var tree := main_node.get_tree()
	for i in range(5):
		await tree.process_frame
	NewbieVerify._bind(main_node)
	_bm = main_node.get("battle_manager")
	NewbieVerify._fresh(main_node.get("game_state"), main_node.get("martial_meridian_system"))
	(main_node.get("newbie_village") as NewbieVillage).grant_basics()
	var road := view in ["zhao", "dart"]
	NewbieVerify._enter(BattleManager.ENCOUNTER_BANDITS if road else NewbieVillage.ENC_SCOUT)
	_bm.phase = BattleManager.Phase.ATB_TICK
	if road:
		_bm.hero.set_grid_cell(Vector2i(7, 5), true)
		if view == "dart":
			_bm._execute_bandit_turn(_bm.allies[0], false)
			_bm.hud.stop_intro()
			while _bm.fx_root.get_node_or_null("ThrownDart") == null:
				await tree.process_frame
			for i in range(4):
				await tree.process_frame
		else:
			_bm._begin_hero_turn()
	else:
		_bm._begin_hero_turn()
		if view != "breathe":
			_bm.execute_hero_skill(5, _bm.hero.grid_cell, Vector2i.ZERO, true)
			var scout: BattleUnit = _bm.dummies[0]
			scout.set_grid_cell(_bm.hero.grid_cell + Vector2i(1, 0), true)
			_bm._begin_hero_turn()
			if view == "back":
				var spot: Vector2i = (main_node.get("battle_coach") as BattleCoach).back_cell
				_bm.execute_hero_move(spot, true)
				_bm.execute_hero_skill(0, scout.grid_cell, scout.grid_cell - spot, false)
				await _bm.hero_turn_ended
	_bm.hud.stop_intro()
	if view != "dart":
		for i in range(12 if view == "back" else 150):
			await tree.process_frame
	main_node.call("_save_screenshot", out_path)
	tree.quit(0)
