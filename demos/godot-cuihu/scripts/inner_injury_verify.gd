class_name InnerInjuryVerify
extends RefCounted

## 内伤、外伤和拳劲门禁（看板 #118，规则在 inner_injury.gd、ward.gd）

static var _bm: BattleManager


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	_bm = main_node.get("battle_manager")
	WardVerify._bm = _bm
	WardVerify._main = main_node
	var gs: GameStateStore = main_node.get("game_state")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			stats["passed"] = int(stats["passed"]) + 1
			print("[INJURY_OK] %s %s" % [label, detail])
		else:
			failures.append(label)
			push_error("[INJURY_FAIL] %s %s" % [label, detail])
	_bm.use_prototype_hero_stats = false
	_bm.set_combat_rng_override(0.99)
	gs.reset_to_new_game(false)
	ms.reset_to_showcase_state(false)

	# 1. 每招都写了内伤占几成
	var missing: Array[String] = []
	for sk: Dictionary in BattleManager.SKILLS + BattleManager.WUDANG_SKILLS.values() + JianghuArts.SKILLS.values() + [BattleManager.BARE_FIST]:
		if float(sk["mult"]) > 0.0 and not InnerInjury.SHARE.has(sk["id"]):
			missing.append(str(sk["id"]))
	check.call(missing.is_empty(), "every_attack_has_a_share", str(missing))

	# 2. 绵掌七成是内伤：外伤加内伤等于原来的伤害，预告和真打一样
	ms.equip_skill("cotton_palm")
	WardVerify._enter("wudang_spar_song")
	var hero := _bm.hero
	var foe := _bm.dummies[0]
	var idx := _slot("cotton_palm")
	foe.ward = 0
	foe.ward_broken = 2
	WardVerify._face(foe)
	hero.qi = hero.max_qi
	var full := foe.max_qi
	foe.qi = full
	var hp := foe.hp
	var est := _bm.estimate_damage(hero, foe, idx, hero.grid_cell)
	_bm.execute_hero_skill(idx, foe.grid_cell, Vector2i(1, 0), true)
	var per := InnerInjury.RATE * full / foe.max_hp
	check.call(foe.inner_wound > 0 and foe.inner_wound == int(est["wound"]) and hp - foe.hp == int(est["damage"]), "hit_matches_preview", "原 %d，外伤 %d，内伤 %d" % [est["raw"], hp - foe.hp, foe.inner_wound])
	check.call(absf(hp - foe.hp + foe.inner_wound / per - int(est["raw"])) < 2.0 / per + 2.0 and hp - foe.hp < int(est["raw"]) * 0.4, "cotton_palm_is_mostly_inner")
	check.call(foe.max_qi + foe.inner_wound == full and foe.qi == foe.max_qi and InnerInjury.full_qi(foe) == full, "wound_lowers_the_qi_cap", "%d/%d" % [foe.max_qi, full])

	# 3. 最多七成，再多的算外伤
	InnerInjury.strike(foe, 99999, 1.0)
	InnerInjury.settle(foe)
	var over := InnerInjury.preview(foe, 100, 1.0)
	check.call(foe.inner_wound == roundi(full * 0.7) and int(over["outer"]) == 100 and int(over["wound"]) == 0, "wound_caps_at_70pct", str(foe.inner_wound))

	# 4. 护体回得慢，伤到头是三成
	Ward.setup(foe, 48, 100)
	foe.ward = 20
	foe.ward_regen = 0.1
	Ward.end_turn(foe)
	check.call(foe.ward == 23, "ward_regens_at_30pct", str(foe.ward))
	foe.ward = 0
	foe.ward_broken = 1
	Ward.end_turn(foe)
	check.call(foe.ward == 9, "ward_restarts_lower", str(foe.ward))

	# 5. 绵劲：练内功的伤真气，不掉几点气血；没真气可伤了才扣气血
	InnerInjury.heal(foe, 1.0)
	check.call(foe.inner_wound == 0 and foe.max_qi == full, "heal_restores_the_cap")
	foe.mianjin = 2
	foe.mianjin_turns = 1
	hp = foe.hp
	_bm._tick_ailments(foe, true)
	check.call(foe.inner_wound > 0 and hp - foe.hp <= 1, "mianjin_wounds_the_qi", "%d / %d" % [hp - foe.hp, foe.inner_wound])

	# 6. 调息、养气运功养内伤，强身的内功不管
	for row: Array in [["rest", 15], ["art_tuna_basic", 20], ["art_wudang_chunyang", 0]]:
		InnerInjury.clear(hero)
		hero.max_qi = 200
		hero.inner_wound = 100
		hero.max_qi = 100
		hero.qi = 50
		if row[0] == "rest":
			InnerArts.rest(hero)
		else:
			hero.front_art = str(row[0])
			InnerArts.channel_qi(hero, 0, 0)
		check.call(hero.inner_wound == 100 - int(row[1]) * 2 and hero.max_qi + hero.inner_wound == 200, "recovers_%s" % row[0], str(hero.inner_wound))
	# 真的运一次功：先养伤抬上限，再加真气，主角和对手一样；伤重了自己会想到养
	for u: BattleUnit in [hero, foe]:
		var kept := [u.front_art, u.art_ranks.duplicate()]
		u.front_art = "art_taihua_yangqi"
		u.art_ranks["art_taihua_yangqi"] = 1
		InnerInjury.clear(u)
		u.statuses.clear()
		u.inner_wound = 100
		u.max_qi = 100
		u.qi = 100
		u.channel_cd = 0
		u.qi_buff_turns = 0
		u.next_hit_bonus = 0.0
		var wants := false
		if u.is_player:
			ms.learn_internal_art("art_taihua_yangqi")
			ms.set_primary_internal("art_taihua_yangqi", false)
			_bm._sync_loadout()
			u.front_art = "art_taihua_yangqi"
			_bm._begin_hero_turn()
			_bm.skill_cooldowns.fill(0)
			wants = _bm._wants_channel()
			_bm.execute_hero_skill(5, u.grid_cell, Vector2i.ZERO, true) # 走真的出招
		else:
			Ward.setup(hero, 50, 9999)
			wants = EnemyAI._plan_art(u, {}) == EnemyAI.CHANNEL
			await _bm._enemy_channel(u, true, 0)
		check.call(wants, "wounded_%s_wants_to_nourish" % ("hero" if u.is_player else "foe"))
		check.call(u.max_qi == 140 and u.inner_wound == 60 and u.qi == 140, "nourish_heals_first_then_fills_%s" % ("hero" if u.is_player else "foe"), "%d/%d 内伤 %d" % [u.qi, u.max_qi, u.inner_wound])
		u.front_art = kept[0]
		u.art_ranks = kept[1]
	ms.reset_to_showcase_state(false)
	# 7. 重开、下一场都清掉
	_bm.restart_battle()
	check.call(_bm.hero.inner_wound == 0 and _bm.dummies[0].inner_wound == 0 and _bm.dummies[0].max_qi == full, "restart_clears", str(_bm.dummies[0].max_qi))
	hero = _bm.hero

	# 8. 换前台内功，内伤还是那么重
	_bm.dummies[0].set_grid_cell(Vector2i(10, 5), true)
	_bm._begin_hero_turn()
	hero.inner_wound = hero.max_qi / 2
	hero.max_qi -= hero.inner_wound
	hero.qi = hero.max_qi
	var was := InnerInjury.severity(hero)
	var switched := not ms.sub_internal_ids.is_empty() and _bm.switch_front_art(ms.sub_internal_ids[0])
	check.call(switched and absf(InnerInjury.severity(hero) - was) < 0.02 and hero.qi <= hero.max_qi, "switching_keeps_the_wound", "%.2f -> %.2f" % [was, InnerInjury.severity(hero)])
	WardVerify._leave()

	# 9. 对手的阴掌也伤主角的真气
	WardVerify._enter("wudang_arena_heipao")
	foe = _bm.dummies[0]
	hero = _bm.hero
	WardVerify._face(foe)
	hero.ward = 0
	hero.ward_broken = 2
	hp = hero.hp
	var raw := int(EnemyAI.estimate_enemy_damage(foe, hero, "arena_yin_palm", foe.grid_cell)["damage"])
	_bm._resolve_bandit_hit(foe, hero, "arena_yin_palm", EnemyAI.get_skill("arena_yin_palm"), Vector2i(-1, 0), {})
	check.call(hero.inner_wound > 0 and absf(hp - hero.hp - raw * 0.5) <= 3.0, "enemy_palm_wounds_the_hero", "%d：外伤 %d，内伤 %d" % [raw, hp - hero.hp, hero.inner_wound])
	WardVerify._leave()

	# 10. 没练内功的（喽啰、野兽、木桩）全算外伤
	for eid: String in ["cuihu_scout", "houshan_tiger", BattleManager.ENCOUNTER_TRAINING]:
		WardVerify._enter(eid)
		var r := InnerInjury.preview(_bm.dummies[0], 100, 0.7)
		check.call(int(r["outer"]) == 100 and int(r["wound"]) == 0, "no_inner_art_all_outer_" + eid)
		WardVerify._leave()

	# 11. 拳劲：拳掌打中攒一层，到五层为止，只帮拳掌；一回合没用掉一层
	ms.equip_skill("wudang_fist")
	WardVerify._enter("wudang_spar_song")
	hero = _bm.hero
	foe = _bm.dummies[0]
	foe.max_hp = 99999
	foe.hp = 99999
	idx = _slot("wudang_fist")
	var fist := Ward.skill_power(hero, "wudang_fist")
	var sword := Ward.skill_power(hero, "taiyi_sword")
	for i in range(7):
		foe.ward = foe.max_ward
		WardVerify._face(foe)
		hero.qi = hero.max_qi
		_bm.execute_hero_skill(idx, foe.grid_cell, Vector2i(1, 0), true)
		if i == 0:
			check.call(hero.fist_force == 1, "fist_adds_a_layer", str(hero.fist_force))
	check.call(hero.fist_force == Ward.MAX_FIST_FORCE and absi(Ward.skill_power(hero, "wudang_fist") - roundi(fist * 1.5)) <= 1 and Ward.skill_power(hero, "taiyi_sword") == sword, "five_layers_help_fists_only", "%d -> %d" % [fist, Ward.skill_power(hero, "wudang_fist")])
	hero.fist_used = false
	_bm._end_unit_turn(hero)
	check.call(hero.fist_force == Ward.MAX_FIST_FORCE - 1, "idle_turn_loses_a_layer")
	_bm._refresh_hud_all()
	check.call(_bm.hud.hero_buff_label.text.contains("拳劲 4"), "hud_shows_fist_force", _bm.hud.hero_buff_label.text)
	# 被闪开：不受内伤，拳劲不涨也不掉；追击也带内伤；打到一半重开，记着的内伤一起清
	WardVerify._face(foe)
	InnerInjury.heal(foe, 1.0)
	hero.qi = hero.max_qi
	foe.dodge_rate = 1.0
	_bm.set_combat_rng_override(0.0)
	_bm.execute_hero_skill(idx, foe.grid_cell, Vector2i(1, 0), true)
	check.call(foe.inner_wound == 0 and foe.pending_wound == 0 and hero.fist_force == 4, "dodge_leaves_no_wound", str(hero.fist_force))
	foe.dodge_rate = 0.0
	hero.crit_rate = 0.0
	hero.combo_rate = 1.0
	foe.max_hp = 760
	foe.hp = 760
	foe.ward = 0
	foe.ward_broken = 2
	WardVerify._face(foe)
	est = _bm.estimate_damage(hero, foe, idx, hero.grid_cell)
	_bm.execute_hero_skill(idx, foe.grid_cell, Vector2i(1, 0), true)
	check.call(foe.inner_wound > int(est["wound"]) and foe.pending_wound == 0, "combo_wounds_too", "%d > %d" % [foe.inner_wound, est["wound"]])
	_bm.set_combat_rng_override(0.99)
	InnerInjury.strike(foe, 200, 1.0)
	_bm.restart_battle()
	check.call(_bm.dummies[0].pending_wound == 0 and _bm.dummies[0].inner_wound == 0, "restart_drops_the_pending_wound")
	check.call(_bm.hero.fist_force == 0, "restart_clears_fist_force")
	WardVerify._leave()

	if failures.is_empty():
		print("[INJURY_VERIFY_PASS] All %d inner injury checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		print("[INJURY_VERIFY_FAIL] %s" % ", ".join(failures))
		tree.quit(1)


static func _slot(id: String) -> int:
	for i in range(_bm.skills.size()):
		if str(_bm.skills[i]["id"]) == id:
			return i
	return -1


## 实机截图：--injury-shots=<目录>。绵掌打出内伤、对手的真气条、自己中了阴掌、拳劲
static func capture(main_node: Node, dir: String) -> void:
	var tree := main_node.get_tree()
	_bm = main_node.get("battle_manager")
	WardVerify._bm = _bm
	WardVerify._main = main_node
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	_bm.use_prototype_hero_stats = false
	ms.reset_to_showcase_state(false)
	for sid: String in ["wudang_fist", "cotton_palm", "iron_palm", "taiji_fist"]:
		ms.equip_skill(sid)
	_bm.set_combat_rng_override(0.99)
	WardVerify._enter("wudang_arena_heipao")
	var hero := _bm.hero
	var foe := _bm.dummies[0]
	WardVerify._face(foe)
	foe.ward = 1
	foe.ward_shown = 1
	hero.fist_force = 2
	hero.qi = hero.max_qi
	_bm.hovered_cell = foe.grid_cell
	_bm._refresh_hover_feedback()
	_bm.select_skill(_slot("cotton_palm"))
	await WardVerify._shot(tree, dir + "/injury-0-preview.png", 0.8)
	_bm.cancel_skill_selection()
	_bm.set_simulation_frozen(false)
	_bm.execute_hero_skill(_slot("cotton_palm"), foe.grid_cell, Vector2i(1, 0), false)
	while foe.inner_wound == 0 and _bm.phase == BattleManager.Phase.ANIMATING:
		await tree.process_frame
	await WardVerify._shot(tree, dir + "/injury-1-cotton-palm.png", 0.25)
	while _bm.phase == BattleManager.Phase.ANIMATING:
		await tree.process_frame
	_bm.set_simulation_frozen(true)
	for i in range(2):
		hero.ward = 0
		hero.ward_broken = 2
		_bm._resolve_bandit_hit(foe, hero, "arena_yin_palm", EnemyAI.get_skill("arena_yin_palm"), Vector2i(-1, 0), {})
	_bm._begin_hero_turn()
	_bm.hovered_cell = foe.grid_cell
	_bm._refresh_hover_feedback()
	_bm._refresh_hud_all()
	await WardVerify._shot(tree, dir + "/injury-2-hero-wounded.png", 1.6)
	tree.quit(0)
