class_name MeridianPerksVerify
extends RefCounted

## 大穴特效在战斗里真的起作用（看板 #149），由 meridian_verify 调。每条先量没有特效时的数，再挂上特效比。

static var _bm: BattleManager


static func _fight(perks: Array[String]) -> BattleUnit:
	_bm.restart_battle(true)
	_bm.set_simulation_frozen(true)
	_bm.hero.meridian_perks = perks
	_bm._sync_loadout()
	_bm.hero.set_grid_cell(Vector2i(6, 5), true)
	_bm.hero.set_facing_dir(Vector2i(1, 0))
	var foe: BattleUnit = _bm.dummies[0]
	foe.set_grid_cell(Vector2i(7, 5), true)
	foe.set_facing_dir(Vector2i(-1, 0))
	foe.hp = foe.max_hp
	return foe


static func _raw(foe: BattleUnit, idx: int = 0) -> int:
	return int(_bm.estimate_damage(_bm.hero, foe, idx, _bm.hero.grid_cell)["raw"])


static func _enemy_raw(foe: BattleUnit) -> int:
	return int(EnemyAI.estimate_enemy_damage(foe, _bm.hero, "iron_arm_cleave", foe.grid_cell)["damage"])


static func run(ms: MartialMeridianSystem, bm: BattleManager, check: Callable) -> void:
	_bm = bm
	bm.clear_combat_rng_hooks()
	bm.set_combat_rng_override(0.99)
	var hero := bm.hero

	# 圆满的大穴真的挂到主角身上，歇着的不算
	ms.reset_all_meridians(false)
	MeridianVerify.open_path(ms, "chong", 4)
	bm.restart_battle(true)
	check.call(hero.meridian_perks == ms.active_perks() and hero.meridian_perks.size() == 1, "perks_reach_the_hero", str(hero.meridian_perks))

	var foe := _fight(["switch"])
	var plain := _raw(foe)
	hero.last_move_id = str(bm.skills[0]["id"])
	var same := _raw(foe)
	hero.last_move_id = "别的招"
	check.call(same == plain and _raw(foe) > plain, "perk_switch", "%d %d" % [plain, _raw(foe)])
	bm.execute_hero_skill(0, Vector2i(7, 5), Vector2i(1, 0), true)
	check.call(hero.last_move_id == str(bm.skills[0]["id"]), "perk_switch_remembers_the_move", hero.last_move_id)

	_fight(["thrift"])
	var idx := 3
	var full_cost := bm.get_effective_skill_qi_cost(idx)
	hero.qi = int(hero.max_qi * 0.29)
	check.call(full_cost > 0 and absi(bm.get_effective_skill_qi_cost(idx) - roundi(full_cost * 0.7)) <= 1, "perk_thrift", "%d %d" % [full_cost, bm.get_effective_skill_qi_cost(idx)])

	_fight([])
	hero.neili_by_vein = {"guiyuan": 0.0}
	var short := Wuxing.fulfil(hero, "zhenwu_sword")
	var short_mixed := Wuxing.fulfil(hero, "taiji_sword")
	hero.meridian_perks = ["allflow"]
	check.call(is_equal_approx(Wuxing.fulfil(hero, "zhenwu_sword"), (1.0 + short) / 2.0) and is_equal_approx(Wuxing.fulfil(hero, "taiji_sword"), short_mixed), "perk_allflow_fills_half_for_other_elements", str(short))

	foe = _fight(["rock"])
	var hurt := _enemy_raw(foe)
	bm.action_rest()
	check.call(hero.steady and absi(_enemy_raw(foe) - roundi(hurt * 0.9)) <= 1, "perk_rock", "%d %d" % [hurt, _enemy_raw(foe)])
	bm._begin_hero_turn()
	check.call(not hero.steady, "perk_rock_ends_on_own_turn")
	bm.has_moved_this_turn = true
	bm.action_rest()
	check.call(not hero.steady, "perk_rock_needs_standing_still")
	bm._begin_hero_turn()
	hero.stamina = hero.max_stamina
	bm.skill_cooldowns[4] = 0
	bm.execute_hero_skill(4, Vector2i(6, 7), Vector2i.ZERO, true)
	var lit := bm._light_this_turn
	bm.action_rest()
	check.call(lit and not hero.steady, "perk_rock_not_after_qinggong")

	_fight(["unbroken"])
	Ward.strike(hero, hero.max_ward * 2, 100)
	check.call(hero.ward_broken == 0 and hero.ward == maxi(1, roundi(hero.max_ward * 0.1)), "perk_unbroken_holds_once", str(hero.ward))
	Ward.strike(hero, hero.max_ward * 2, 100)
	check.call(hero.ward_broken > 0, "perk_unbroken_only_once")

	foe = _fight(["press"])
	var crit := float(bm.estimate_damage(hero, foe, 0, hero.grid_cell)["crit_rate"])
	Statuses.add(foe, "burn", 1)
	check.call(is_equal_approx(float(bm.estimate_damage(hero, foe, 0, hero.grid_cell)["crit_rate"]), crit + 0.15), "perk_press", str(crit))
	bm.set_combat_rng_override(crit + 0.10)
	check.call(bool(bm._resolve_hero_hit_damage(0, foe)["crit"]), "perk_press_really_crits")
	bm.set_combat_rng_override(0.99)

	foe = _fight([])
	foe.ward_broken = 2
	var open_plain := _raw(foe)
	hero.meridian_perks = ["opening"]
	var open_more := _raw(foe)
	foe.ward_broken = 0
	check.call(open_more > open_plain and _raw(foe) == open_plain, "perk_opening", "%d %d" % [open_plain, open_more])

	var left: Array[int] = []
	for perks: Array[String] in [[] as Array[String], ["chain"] as Array[String]]:
		foe = _fight(perks)
		foe.hp = foe.max_hp
		hero.crit_rate = 1.0
		bm.set_combat_rng_override(0.5)
		hero.qi = hero.max_qi
		hero.sword_qi = 0
		bm.execute_hero_skill(3, Vector2i(7, 5), Vector2i(1, 0), true)
		left.append(bm.skill_cooldowns[3])
	bm.set_combat_rng_override(0.99)
	check.call(left[1] == left[0] - 1, "perk_chain", str(left))
	# 动画那条路自己记账，单独走一遍：横扫和剑阵
	bm.speed_mult = 2.0
	for pair: Array in [[2, "cuihu_sweep"], [3, "sword_array_ult"]]:
		foe = _fight(["chain"])
		bm.set_skill_slot(BattleManager.skill_def(pair[1]))
		hero.crit_rate = 1.0
		bm.set_combat_rng_override(0.5)
		hero.qi = hero.max_qi
		bm.execute_hero_skill(pair[0], Vector2i(7, 5), Vector2i(1, 0))
		for i in range(1200):
			await bm.get_tree().process_frame
			if bm.phase != BattleManager.Phase.ANIMATING:
				break
		check.call(bm.phase != BattleManager.Phase.ANIMATING and bm.skill_cooldowns[pair[0]] == int(bm.skills[pair[0]]["cd"]) - 1, "perk_chain_animated_%s" % pair[1], str(bm.skill_cooldowns))
	bm.speed_mult = 1.0
	bm.set_combat_rng_override(0.99)

	_fight([])
	hero.qi = 0
	var rest_plain := int(InnerArts.rest(hero)["qi"])
	hero.qi = 0
	hero.meridian_perks = ["tide"]
	check.call(int(InnerArts.rest(hero)["qi"]) == rest_plain + 40, "perk_tide", str(rest_plain))

	_fight(["surge"])
	hero.ward = 1
	var none := MeridianPerks.spend_qi(hero, 60)
	var some := MeridianPerks.spend_qi(hero, 60)
	check.call(none == 0 and some == roundi(hero.max_ward * 0.05) and hero.surge_qi == 20, "perk_surge", "%d %d" % [none, some])

	_fight(["slip"])
	var dodge := hero.get_dodge_rate()
	bm._after_landing()
	check.call(is_equal_approx(hero.get_dodge_rate(), dodge + 0.20), "perk_slip")
	bm._begin_hero_turn()
	check.call(is_equal_approx(hero.get_dodge_rate(), dodge), "perk_slip_ends_on_own_turn")

	bm.set_encounter(BattleManager.ENCOUNTER_BANDITS) # 木桩不拦人
	_fight([])
	var light_cd := int(bm.skills[4]["cd"])
	var pressed := bm.get_pressed_cells(hero).size()
	_fight(["traceless"])
	check.call(int(bm.skills[4]["cd"]) == light_cd - 1 and pressed > 0 and bm.get_pressed_cells(hero).is_empty(), "perk_traceless", "%d %d" % [light_cd, pressed])

	foe = _fight([])
	var power := Ward.skill_power(hero, str(bm.skills[3]["id"]), foe)
	hero.meridian_perks = ["siege"]
	check.call(absi(Ward.skill_power(hero, str(bm.skills[3]["id"]), foe) - roundi(power * 1.15)) <= 1, "perk_siege", str(power))

	var burns: Array[int] = []
	for perks: Array[String] in [[] as Array[String], ["follow"] as Array[String]]:
		foe = _fight(perks)
		hero.combo_rate = 1.0
		bm.skills[0] = bm.skills[0].duplicate(true)
		bm.skills[0]["apply"] = {"burn": 1}
		bm.combat_rng_hook = func(kind: String, _a: BattleUnit, _d: BattleUnit) -> float: return 0.0 if kind == "combo" else 0.99
		bm.execute_hero_skill(0, Vector2i(7, 5), Vector2i(1, 0), true)
		burns.append(Statuses.layers(foe, "burn"))
	bm.clear_combat_rng_hooks()
	check.call(burns == [1, 2], "perk_follow", str(burns))
	check.call(MeridianPerks.follow_marks({}) == {"bleed": 1} and MeridianPerks.follow_marks({"pulse": 1}).is_empty(), "perk_follow_bleeds_when_the_move_has_nothing")

	# 战斗里的字和数据表对得上：十八个特效，每个不是加属性就是在 MeridianPerks 里
	var code := FileAccess.get_file_as_string("res://scripts/meridian_perks.gd") + FileAccess.get_file_as_string("res://scripts/battle_manager.gd") + FileAccess.get_file_as_string("res://scripts/inner_arts.gd")
	var idle := PackedStringArray()
	var count := 0
	for mid in MartialMeridianSystem.MERIDIAN_ORDER:
		for nd: Dictionary in (ms.meridians_by_id[mid] as Dictionary)["nodes"]:
			if nd.has("perk"):
				count += 1
				if (nd["perk"]["bonuses"] as Dictionary).is_empty() and not code.contains("\"%s\")" % nd["perk"]["id"]):
					idle.append(str(nd["perk"]["id"]))
	check.call(count == 18 and idle.is_empty(), "every_perk_does_something", ", ".join(idle))
	bm.restart_battle(true)
	bm.set_simulation_frozen(true)
