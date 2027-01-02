class_name StatusesVerify
extends RefCounted

## --verify-statuses：状态、各重特效、运功和调息、敌人用内功、自动战斗用轻功（看板 #114）
## --statuses-shots=<目录>：头顶状态印、敌人运功、武学页的各重特效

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
			print("[STATUSES_OK] %s %s" % [label, detail])
		else:
			failures.append(label)
			push_error("[STATUSES_FAIL] %s %s" % [label, detail])
	_bm.use_prototype_hero_stats = false
	_bm.set_combat_rng_override(0.99)
	gs.reset_to_new_game(false)
	ms.reset_to_starter_state(false)
	gs.receive_practice_sword()
	for k: String in ["taiyi_sword", "tiger_claw", "liangyi_sword", "zhenwu_sword", "taiji_sword", "heyun_step", "tiyun_zong", "qi_channel"]:
		ms.learn_skill(k)
	_front(ms, InnerArts.CHUNYANG, 1)

	# 招式只能用 apply 上状态，旧的 slow_move / slow_turns 已经没人读
	var stale: Array[String] = []
	var moves: Dictionary = EnemyAI.load_data()["enemy_skills"]
	for id: String in moves:
		var move: Dictionary = moves[id]
		if move.has("slow_move") or move.has("slow_turns") or not Statuses.INFO.has_all((move.get("apply", {}) as Dictionary).keys()):
			stale.append(id)
	check.call(stale.is_empty(), "enemy_moves_use_real_statuses", str(stale))

	# ---------- 1. 六种状态
	_enter("wudang_spar_song")
	var hero := _bm.hero
	var foe := _bm.dummies[0]
	for id: String in Statuses.ORDER:
		foe.is_boss = false
		foe.statuses.clear()
		Statuses.add(foe, id, 99)
		check.call(Statuses.layers(foe, id) == int(Statuses.INFO[id]["max"]) and Wuxing.CHARS.has(Statuses.INFO[id]["vein"]), "cap_" + id)
	foe.is_boss = true
	foe.statuses.clear()
	check.call(Statuses.add(foe, "root", 3) == 1 and Statuses.layers(foe, "root") == 1, "boss_takes_one_root")
	foe.is_boss = false
	foe.statuses = {"root": 2}
	var steps := foe.get_effective_move_range()
	foe.statuses.clear()
	check.call(steps == maxi(1, foe.get_effective_move_range() - 2) or steps == foe.get_effective_move_range() - 2, "root_slows", str(steps))
	Statuses.add(foe, "burn", 5)
	foe.ward = foe.max_ward
	foe.ward_broken = 0
	var hp := foe.hp
	_bm._tick_statuses(foe)
	check.call(foe.hp == hp and foe.ward == foe.max_ward - roundi(foe.max_ward * 0.2), "burn_eats_ward_first", "%d/%d" % [foe.ward, foe.max_ward])
	foe.ward_broken = 1
	foe.ward = 0
	_bm._tick_statuses(foe)
	check.call(hp - foe.hp == roundi(foe.max_hp * 0.10), "burn_eats_blood_when_broken", str(hp - foe.hp))
	hero.statuses = {"poison": 5}
	hero.hp = 3
	_bm._tick_statuses(hero)
	check.call(hero.hp == 1 and hero.is_alive, "poison_never_kills_hero")
	hero.hp = 100
	hero.apply_heal(100, 0)
	check.call(hero.hp == 150, "poison_halves_healing", str(hero.hp))
	hero.statuses = {"frost": 2}
	hero.qi = 0
	hero.apply_heal(0, 50)
	check.call(hero.qi == 40, "frost_slows_qi", str(hero.qi))
	hero.statuses = {"bleed": 2}
	hero.hp = hero.max_hp
	_bm._pay_bleed(hero, 3)
	check.call(hero.max_hp - hero.hp == roundi(hero.max_hp * 0.06), "bleed_hurts_when_walking", str(hero.max_hp - hero.hp))
	var clean := InnerArts.deal_mult(foe, foe.vein)
	foe.statuses = {"slack": 3}
	check.call(is_equal_approx(InnerArts.deal_mult(foe, foe.vein), clean * 0.76), "slack_softens_blows")
	foe.statuses = {"slack": 1, "burn": 3}
	_bm._end_unit_turn(foe)
	check.call(foe.statuses == {"burn": 2}, "layers_fade_each_turn", str(foe.statuses))
	hero.statuses = {"poison": 2, "bleed": 1}
	Statuses.cleanse(hero, 2)
	check.call(Statuses.total(hero) == 1, "cleanse_takes_layers", str(hero.statuses))

	# ---------- 2. 调息和两种运功
	hero.statuses = {"burn": 1, "slack": 2}
	hero.qi = 0
	hero.hp = 100
	hero.ward_broken = 0
	hero.ward = 0
	hero.stamina = 0
	InnerArts.rest(hero)
	check.call(hero.hp > 100 and hero.qi > 0 and hero.ward == roundi(hero.max_ward * 0.15) and hero.stamina == 15 and hero.statuses == {"slack": 1}, "rest_restores_everything", "%d %d %d %d" % [hero.hp, hero.qi, hero.ward, hero.stamina])
	hero.statuses.clear()
	_turn()
	hero.qi = 39
	check.call(not _bm.can_afford(5), "channel_needs_qi")
	hero.qi = 90
	_cast(5)
	check.call(hero.qi_buff_turns == 3 and hero.qi == 50 and _bm.skill_cooldowns[5] >= 3, "strong_channel_costs_qi", "%d 回合 真气 %d" % [hero.qi_buff_turns, hero.qi])
	var lasted := 0
	while hero.qi_buff_turns > 0 and lasted < 9:
		lasted += 1
		_bm._end_unit_turn(hero)
	check.call(lasted == 3, "buff_lasts_three_turns", str(lasted))
	hero.qi_buff_turns = 3
	Ward.setup(hero, 60, 100)
	hero.ward = 1
	Ward.strike(hero, 500, 500)
	check.call(hero.ward_broken > 0 and hero.qi_buff_turns == 0, "breaking_ends_the_buff")
	_leave()
	_front(ms, InnerArts.TUNA, 1)
	_enter("wudang_spar_song")
	_turn()
	hero.qi = 20
	_cast(5)
	check.call(hero.qi == 80 and is_equal_approx(hero.next_hit_bonus, 0.25) and hero.qi_buff_turns == 0, "breathing_restores_qi_and_primes_next_hit", "%d %.2f" % [hero.qi, hero.next_hit_bonus])
	_leave()

	# ---------- 3. 内功各重特效
	_front(ms, InnerArts.CHUNYANG, 4)
	_enter("wudang_spar_song")
	foe = _bm.dummies[0]
	hero.set_grid_cell(foe.grid_cell - Vector2i(1, 0), true)
	_turn()
	_cast(5)
	check.call(Statuses.layers(foe, "burn") == 2, "chunyang_four_burns_the_ring", str(foe.statuses))
	_leave()
	_front(ms, InnerArts.TAIJI, 10)
	_enter("wudang_spar_song")
	foe = _bm.dummies[0]
	check.call(hero.max_taiji == 5 and hero.taiji == 1, "taiji_opens_with_a_layer", "%d/%d" % [hero.taiji, hero.max_taiji])
	hero.taiji = 5
	check.call(is_equal_approx(InnerArts.take_mult(hero), 0.75) and InnerArts.reflects(hero), "full_taiji_softens_and_returns")
	_leave()
	_front(ms, InnerArts.HOUTU, 5)
	_enter("wudang_spar_song")
	foe = _bm.dummies[0]
	hero.set_grid_cell(foe.grid_cell - Vector2i(1, 0), true)
	var cap := hero.max_ward
	_turn()
	_cast(5)
	check.call(hero.max_ward == cap + roundi(cap * 0.5) and Statuses.layers(foe, "root") >= 1, "houtu_raises_ward_and_roots", "%d>%d" % [cap, hero.max_ward])
	InnerArts.end_buff(hero)
	check.call(hero.max_ward == cap and hero.ward <= cap, "ward_cap_comes_back")
	_leave()
	_front(ms, InnerArts.YIJIN, 10)
	_enter("wudang_spar_song")
	hero.apply_damage(99999, true, hero.position)
	var saved := hero.is_alive and hero.hp == roundi(hero.max_hp * 0.3)
	hero.apply_damage(99999, true, hero.position)
	check.call(saved and not hero.is_alive, "yijin_saves_once")
	_leave()

	# ---------- 4. 招式各重特效：每条都有字，改的那几项战斗里都认得
	var known := ["apply", "worn", "broken_sword_qi", "next_move", "mianjin_turns", "back_apply", "crowd_bonus", "next_hit", "behind_cd", "cleanse", "sword_qi", "full_cd", "cd", "taiji_deal", "taiji_keep", "range", "detonate_bonus", "broken_lock", "knockback", "wall_root", "mianjin_bonus", "hit_ward", "bleed_bonus", "slip", "first_free", "ward_crush"]
	var code := FileAccess.get_file_as_string("res://scripts/battle_manager.gd") + FileAccess.get_file_as_string("res://scripts/jianghu_arts.gd")
	var bad: Array[String] = []
	for sid: String in MovePerks.TABLE:
		if BattleManager.skill_def(sid).is_empty():
			bad.append(sid)
		var last := 0
		for p: Array in MovePerks.TABLE[sid]:
			if int(p[0]) <= last or str(p[1]).length() > 22:
				bad.append("%s %d" % [sid, p[0]])
			last = int(p[0])
			for key: String in p[2]:
				if not known.has(key) or key != "worn" and not code.contains('"%s"' % key):
					bad.append(sid + "." + key)
	check.call(bad.is_empty() and MovePerks.TABLE.size() >= 17, "every_perk_is_wired", str(bad))
	var ly := BattleManager.skill_def("liangyi_sword")
	check.call(MovePerks.apply(ly, 3) == ly and int(MovePerks.apply(ly, 4)["sword_qi"]) == int(ly["sword_qi"]) + 2, "perk_waits_for_its_rank")
	check.call(int(MovePerks.apply(BattleManager.skill_def("zhenwu_sword"), 7)["range"]) == int(BattleManager.skill_def("zhenwu_sword")["range"]) + 1, "higher_rank_keeps_lower_perks")

	# ---------- 5. 敌人用内功：有名有姓的才有，会运功也会调息，小喽啰和野兽没有
	var missing: Array[String] = []
	for eid: String in EnemyAI.load_data()["encounters"]:
		for u: Dictionary in EnemyAI.get_encounter(eid).get("units", []):
			if u.has("art") and (not InnerArts.CHANNEL.has(u["art"]) or int(u.get("art_rank", 0)) < 1):
				missing.append(str(u["id"]))
	check.call(missing.is_empty(), "enemy_arts_exist", str(missing))
	_front(ms, InnerArts.CHUNYANG, 1)
	_enter("houshan_wolves")
	check.call(_bm.dummies.all(func(d: BattleUnit) -> bool: return d.front_art == ""), "beasts_have_no_art")
	_leave()
	_enter("wudang_spar_song")
	foe = _bm.dummies[0]
	check.call(foe.front_art != "", "song_has_an_art", foe.front_art)
	hero.set_grid_cell(Vector2i(0, 0), true)
	foe.set_grid_cell(Vector2i(10, 7), true)
	hero.ward = hero.max_ward
	foe.qi = foe.max_qi
	foe.hp = foe.max_hp - 200
	hp = foe.hp
	_bm._execute_bandit_turn(foe, true)
	check.call(str(_bm.last_enemy_plan["skill_id"]) == EnemyAI.CHANNEL and foe.hp > hp and foe.qi_buff_turns > 0, "enemy_channels_from_afar", str(_bm.last_enemy_plan["skill_id"]))
	foe.qi = 0
	foe.qi_buff_turns = 0
	_bm._execute_bandit_turn(foe, true)
	check.call(str(_bm.last_enemy_plan["skill_id"]) == EnemyAI.REST and foe.qi > 0, "enemy_rests_when_drained", "%s %d" % [_bm.last_enemy_plan["skill_id"], foe.qi])
	_leave()

	# 隔着几格也先走到人身边，再运会烧一圈的功；认输、倒下、散场后气光都收掉
	_enter("wudang_spar_song")
	foe = _bm.dummies[0]
	foe.art_ranks = {InnerArts.CHUNYANG: 4}
	hero.set_grid_cell(Vector2i(4, 5), true)
	foe.set_grid_cell(Vector2i(8, 5), true)
	hero.max_ward = 900
	hero.ward = 900
	_bm._execute_bandit_turn(foe, true)
	check.call(str(_bm.last_enemy_plan["skill_id"]) != EnemyAI.CHANNEL or Statuses.layers(hero, "burn") > 0, "enemy_walks_up_before_burning_the_ring", "%s %s" % [_bm.last_enemy_plan["skill_id"], hero.statuses])
	var lit := func(u: BattleUnit) -> void:
		u.qi_aura_vfx = QiAuraVFX.new() if u.qi_aura_vfx == null else u.qi_aura_vfx
		if u.qi_aura_vfx.get_parent() == null:
			u.add_child(u.qi_aura_vfx)
			u.qi_aura_vfx.setup(u.sprite_mat)
		u.qi_aura_vfx.activate(-1, true)
	lit.call(foe)
	var was_lit := foe.qi_aura_vfx.is_active
	foe.min_hp = 0
	foe.apply_damage(99999, true, hero.position)
	check.call(was_lit and not foe.qi_aura_vfx.is_active, "aura_goes_out_when_beaten")
	_bm.restart_battle(true)
	_bm.set_simulation_frozen(true)
	foe = _bm.dummies[0]
	lit.call(foe)
	_bm.restart_battle(true)
	check.call(foe.qi_aura_vfx == null or not foe.qi_aura_vfx.is_active, "aura_goes_out_on_restart")
	lit.call(foe)
	_leave()
	check.call(not is_instance_valid(foe) or not foe.qi_aura_vfx.is_active, "aura_goes_out_on_leaving")

	# ---------- 6. 真打一遍：几条要紧的招式特效
	_front(ms, InnerArts.CHUNYANG, 10)
	_enter("wudang_spar_song")
	foe = _bm.dummies[0]
	foe.max_hp = 99999
	foe.min_hp = 1
	var strike := func(sid: String, rank: int, broken: bool) -> void:
		_bm.set_skill_slot(MovePerks.apply(BattleManager.skill_def(sid), rank))
		var idx := int(BattleManager.skill_def(sid)["index"])
		foe.hp = foe.max_hp
		foe.statuses = {}
		foe.stun_turns = 0
		foe.pulse_locks = 0
		foe.set_grid_cell(Vector2i(7, 4), true)
		hero.set_grid_cell(Vector2i(6, 4), true)
		Ward.setup(foe, 60, 100)
		if broken:
			foe.ward = 0
			foe.ward_broken = 2
		_turn()
		hero.qi = hero.max_qi
		_bm.execute_hero_skill(idx, hero.grid_cell if str(_bm.skills[idx]["target_mode"]) == "SELF" else foe.grid_cell, Vector2i(1, 0), true)
	strike.call("tiger_claw", 6, true)
	var plain_locks := foe.pulse_locks
	strike.call("tiger_claw", 10, true)
	check.call(foe.stun_turns > 0 and plain_locks == 1 and Statuses.layers(foe, "slack") >= 2, "tiger_claw_ten_locks_at_once", "%d %s" % [foe.stun_turns, foe.statuses])
	hero.sword_qi = 0
	strike.call("liangyi_sword", 1, true)
	var few := hero.sword_qi
	hero.sword_qi = 0
	strike.call("liangyi_sword", 4, true)
	check.call(hero.sword_qi > few, "liangyi_four_stacks_faster", "%d>%d" % [few, hero.sword_qi])
	strike.call("zhenwu_sword", 7, true)
	check.call(Statuses.layers(foe, "burn") == 3, "zhenwu_seven_burns", str(foe.statuses))
	hero.taiji = 3
	strike.call("taiji_sword", 1, true)
	var spent := hero.taiji
	hero.taiji = 3
	strike.call("taiji_sword", 10, true)
	check.call(spent == 0 and hero.taiji == 1, "taiji_ten_keeps_a_layer", "%d %d" % [spent, hero.taiji])
	_leave()

	# ---------- 7. 自动战斗：真气满着不白运养气功，不连着调息
	_front(ms, InnerArts.TAIHUA, 5)
	_enter("wudang_spar_song")
	_turn()
	hero.qi = hero.max_qi
	var full_wants := _bm._wants_channel()
	hero.qi = 0
	check.call(not full_wants and _bm._wants_channel(), "auto_channels_taihua_only_when_dry")
	hero.statuses = {"burn": 5, "slack": 3}
	var tired_out := Statuses.wants_rest(hero)
	InnerArts.rest(hero)
	_bm._end_unit_turn(hero)
	hero.statuses = {"burn": 5, "slack": 3}
	var again := Statuses.wants_rest(hero)
	_bm._end_unit_turn(hero)
	check.call(tired_out and not again and Statuses.wants_rest(hero), "never_rests_twice_in_a_row", str(hero.statuses))
	hero.statuses = {"bleed": 5}
	check.call(not Statuses.wants_rest(hero), "bleeding_is_no_reason_to_stop")
	hero.statuses = {"burn": 1, "poison": 2}
	hero.ward = 0
	var due := Statuses.upkeep(hero)
	check.call(int(due["burn_hp"]) == roundi(hero.max_hp * 0.02) and int(due["hp"]) > int(due["burn_hp"]), "burn_and_poison_counted_apart", str(due))
	_leave()
	_front(ms, InnerArts.CHUNYANG, 1)

	# ---------- 8. 自动战斗：走不到，跳得到，就跳
	ms.equip_skill("heyun_step", 4)
	_enter("wudang_spar_disciple")
	foe = _bm.dummies[0]
	foe.ward = 0
	foe.ward_broken = 2
	var leaps := 0
	for x in range(1, 9):
		foe.set_grid_cell(Vector2i(9, 4), true)
		foe.set_facing_dir(Vector2i(-1, 0))
		hero.set_grid_cell(Vector2i(x, 4), true)
		_turn()
		hero.stamina = hero.max_stamina
		_bm.skill_cooldowns[3] = 9
		_bm.skill_cooldowns[2] = 9
		_bm.skill_cooldowns[5] = 9
		var tired := hero.stamina
		_bm._run_auto_ai_step(true)
		leaps += int(hero.stamina < tired)
	check.call(leaps > 0, "auto_uses_qinggong", "%d/8" % leaps)
	_leave()

	if failures.is_empty():
		print("[STATUSES_VERIFY_PASS] All %d statuses checks passed!" % int(stats["passed"]))
	else:
		print("[STATUSES_VERIFY_FAIL] %s" % ", ".join(failures))
	tree.quit(0 if failures.is_empty() else 1)


static func _front(ms: MartialMeridianSystem, art: String, rank: int) -> void:
	if not ms.learned_internal_ranks.has(art):
		ms.learn_internal_art(art)
	ms.learned_internal_ranks[art] = rank
	ms.sub_internal_ids.clear()
	ms.primary_internal_id = art


static func _enter(eid: String) -> void:
	_bm.set_encounter(eid)
	_main.call("_enter_battle_immediate", true)
	_bm.set_simulation_frozen(true)


static func _leave() -> void:
	_main.call("_exit_battle_immediate")


static func _turn() -> void:
	_bm.phase = BattleManager.Phase.PLAYER_TURN
	_bm._begin_hero_turn()
	_bm.skill_cooldowns.fill(0)


static func _cast(idx: int) -> void:
	_bm.execute_hero_skill(idx, _bm.hero.grid_cell, Vector2i.ZERO, true)


## 实机截图
static func capture(main_node: Node, dir: String) -> void:
	var tree := main_node.get_tree()
	_main = main_node
	_bm = main_node.get("battle_manager")
	WardVerify._bm = _bm
	var gs: GameStateStore = main_node.get("game_state")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	gs.reset_to_new_game(false)
	ms.reset_to_starter_state(false)
	gs.receive_practice_sword()
	for k: String in ["taiyi_sword", "tiger_claw", "liangyi_sword", "zhenwu_sword", "heyun_step", "qi_channel"]:
		ms.learn_skill(k)
	_front(ms, InnerArts.CHUNYANG, 5)
	_bm.use_prototype_hero_stats = false
	_bm.set_combat_rng_override(0.99)
	_enter("houshan_wolves")
	var cells: Array[Vector2i] = [Vector2i(8, 5), Vector2i(9, 4), Vector2i(9, 6), Vector2i(7, 3), Vector2i(6, 7)]
	var sets: Array[Dictionary] = [{"burn": 3, "slack": 1}, {"bleed": 2}, {"poison": 4, "root": 2}, {"frost": 5}, {"burn": 1, "bleed": 1, "poison": 1}]
	for i in range(_bm.dummies.size()):
		_bm.dummies[i].set_grid_cell(cells[i], true)
		_bm.dummies[i].statuses = sets[i]
	_bm.hero.set_grid_cell(Vector2i(6, 5), true)
	_bm.hero.statuses = {"slack": 2}
	_turn()
	_bm.hovered_cell = Vector2i(8, 5)
	_bm.select_skill(1)
	await WardVerify._shot(tree, dir + "/statuses-1-seals.png", 1.0)
	_leave()
	_enter("wudang_spar_song")
	var foe := _bm.dummies[0]
	_bm.hero.set_grid_cell(Vector2i(4, 5), true)
	foe.set_grid_cell(Vector2i(8, 5), true)
	foe.hp -= 200
	_bm._begin_hero_turn()
	_bm.grid.clear_all_tiles()
	_bm.set_simulation_frozen(false)
	_bm.phase = BattleManager.Phase.ANIMATING
	_bm._enemy_channel(foe, false, _bm._cast_generation)
	await WardVerify._shot(tree, dir + "/statuses-2-enemy-channel.png", 0.75)
	_leave()
	ms.learned_skill_ranks["zhenwu_sword"] = 7
	ms.bonus_meridian_points = 40
	ms.learned_internal_ranks[InnerArts.CHUNYANG] = 8
	for _i in range(4):
		ms.allocate_meridian_node("yang")
	var pages := main_node.get("menu_pages") as MenuPages
	pages.open("martial")
	await WardVerify._shot(tree, dir + "/statuses-3-art.png", 0.8)
	pages.martial_page.set_tab(1)
	pages.martial_page.slot_idx = 3
	pages.martial_page.pick_skill("zhenwu_sword")
	await WardVerify._shot(tree, dir + "/statuses-4-move.png", 0.8)
	tree.quit(0)
