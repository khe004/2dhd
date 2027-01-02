class_name JianghuVerify
extends RefCounted

## 江湖武学门禁（看板 #148）：--verify-jianghu
## 四招和百川诀的规则，五处师父从没学过走到学会，跑腿走到一半存读档接得上

const QUESTS := [JianghuLessons.QUEST_ZHOU, JianghuLessons.QUEST_ZHAO]

static var _main: Node
static var _bm: BattleManager
static var _dq: DialogueQuestManager
static var _ms: MartialMeridianSystem
static var _gs: GameStateStore


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	_main = main_node
	_bm = main_node.get("battle_manager")
	_dq = main_node.get("dialogue_quest_manager")
	_ms = main_node.get("martial_meridian_system")
	_gs = main_node.get("game_state")
	var failures: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[JIANGHU_OK] %s %s" % [label, detail])
		else:
			failures.append(label)
			push_error("[JIANGHU_FAIL] %s %s" % [label, detail])
	(main_node.get("save_manager") as SaveManager).autosave_enabled = false
	_bm.use_prototype_hero_stats = false
	_bm.set_combat_rng_override(0.99)
	_check_rules(check)
	_check_moves(check)
	await _check_animated(check)
	_check_teachers(check)
	_check_errands(check)
	await _check_duels(check)
	await _check_spar(check)
	if failures.is_empty():
		print("[JIANGHU_VERIFY_PASS] All %d jianghu checks passed!" % passed[0])
		tree.quit(0)
	else:
		print("[JIANGHU_VERIFY_FAIL] %s" % str(failures))
		tree.quit(1)


static func _reset() -> void:
	_gs.reset_to_new_game(false)
	_ms.reset_to_starter_state(false)
	_dq.import_state({})


# ------------------------------------------------------------------ 规则

static func _check_rules(check: Callable) -> void:
	var bad: Array[String] = []
	for sid: String in JianghuArts.SKILLS:
		var data := _ms.skills_by_id.get(sid) as SkillData
		if data == null or data.learn_hint == "" or not ResourceLoader.exists("res://assets/ui/skills/%s.png" % sid):
			bad.append(sid)
		for t: Dictionary in [Ward.BREAK_COEFF, InnerInjury.SHARE, MovePerks.TABLE]:
			if not t.has(sid):
				bad.append(sid + " 缺一行")
	check.call(bad.is_empty() and JianghuArts.SKILLS.size() == 4, "every_move_is_complete", str(bad))
	check.call(_ms.internal_arts_by_id.has(JianghuArts.BAICHUAN) and InnerArts.CHANNEL.has(JianghuArts.BAICHUAN) and InnerArts.PERKS.has(JianghuArts.BAICHUAN), "baichuan_is_complete")
	check.call(_ms.validate_data().is_empty(), "martial_data_is_valid", str(_ms.validate_data()))

	var u := BattleUnit.new()
	var worn: Array[String] = ["tongbei_fist", "xiewan_hand", "taiji_sword"]
	var full: Array[String] = ["tongbei_fist", "xiewan_hand", "tiebi_kao", "kaibei_hand", "snow_qinggong"]
	check.call(JianghuArts.worn(u, full, true).is_empty(), "no_bonus_without_baichuan")
	var rows: Array[String] = []
	for row: Array in [[1, worn, false, 0.06, 1.0], [1, worn, true, 0.10, 1.0], [7, full, true, 0.30, 1.0], [10, full, false, 0.20, 0.8], [10, worn, false, 0.08, 1.0]]:
		u.art_ranks = {JianghuArts.BAICHUAN: row[0]}
		var got := JianghuArts.worn(u, row[1], row[2])
		if not is_equal_approx(float(got["all"]), row[3]) or not is_equal_approx(float(got.get("cost", 1.0)), row[4]):
			rows.append("%s -> %s" % [row, got])
	check.call(rows.is_empty(), "baichuan_counts_what_is_worn", str(rows))
	u.free()


# ------------------------------------------------------------------ 四招真打

static func _slot(sid: String) -> int:
	return _bm.skills.find_custom(func(s: Dictionary) -> bool: return str(s["id"]) == sid)


static func _ready_foe(foe: BattleUnit) -> void:
	Ward.setup(foe, 200, 100)
	foe.hp = foe.max_hp
	foe.statuses.clear()
	foe.stun_turns = 0
	_bm.hero.qi = _bm.hero.max_qi


static func _check_moves(check: Callable) -> void:
	_gs.reset_to_new_game(false)
	_ms.reset_to_showcase_state(false)
	for sid: String in JianghuArts.SKILLS:
		_ms.learn(sid)
		_ms.equip_skill(sid)
	WardVerify._main = _main
	WardVerify._bm = _bm
	WardVerify._enter("wudang_spar_song")
	var hero := _bm.hero
	var foe := _bm.dummies[0]
	var est: Dictionary
	for sid: String in JianghuArts.SKILLS:
		var idx := _slot(sid)
		if idx < 0:
			check.call(false, "equipped_%s" % sid)
			continue
		_ready_foe(foe)
		WardVerify._face(foe)
		hero.qi = 100 if sid == "tongbei_fist" else hero.max_qi
		var qi := hero.qi
		var hp := foe.hp
		est = _bm.estimate_damage(hero, foe, idx, hero.grid_cell)
		_bm.execute_hero_skill(idx, foe.grid_cell, Vector2i(1, 0), true)
		check.call(hp - foe.hp == int(est["damage"]) and hp > foe.hp, "%s_matches_preview" % sid, "%d / %d" % [hp - foe.hp, est["damage"]])
		match sid:
			"tongbei_fist":
				check.call(hero.qi > qi, "tongbei_gives_qi", "%d -> %d" % [qi, hero.qi])
			"xiewan_hand":
				check.call(int(foe.statuses.get("slack", 0)) >= 2, "xiewan_leaves_slack", str(foe.statuses))
			"tiebi_kao":
				check.call(foe.grid_cell == Vector2i(10, 5) and foe.stun_turns == 0, "tiebi_pushes_two_cells", str(foe.grid_cell))

	# 铁臂靠把人撞到边上：站不稳的停一回合，首领只封步
	var edge := Vector2i(8, 5)
	while BattleStage.is_in_bounds(edge + Vector2i(1, 0)):
		edge.x += 1
	for boss: bool in [false, true]:
		_ready_foe(foe)
		WardVerify._face(foe)
		hero.set_grid_cell(edge - Vector2i(1, 0), true)
		foe.set_grid_cell(edge, true)
		var was := foe.is_boss
		foe.is_boss = boss
		_bm.execute_hero_skill(_slot("tiebi_kao"), foe.grid_cell, Vector2i(1, 0), true)
		check.call((foe.stun_turns == 1 and not boss) or (boss and foe.stun_turns == 0 and int(foe.statuses.get("root", 0)) >= 1), "tiebi_wall_%s" % ("roots_a_boss" if boss else "stuns"), "晕 %d，%s" % [foe.stun_turns, foe.statuses])
		foe.is_boss = was

	# 开碑手：护体越满越重，破了就没有加成
	var sk: Dictionary = JianghuArts.SKILLS["kaibei_hand"]
	_ready_foe(foe)
	var most := JianghuArts.crush_mult(sk, foe)
	foe.ward = foe.max_ward / 2
	var half := JianghuArts.crush_mult(sk, foe)
	foe.ward_broken = 2
	check.call(is_equal_approx(most, 1.4) and is_equal_approx(half, 1.2) and is_equal_approx(JianghuArts.crush_mult(sk, foe), 1.0), "kaibei_grows_with_ward", "%.2f %.2f" % [most, half])

	# 百川诀运功：别的招冷却各少一回合
	_ms.learn(JianghuArts.BAICHUAN)
	_ms.set_primary_internal(JianghuArts.BAICHUAN, false)
	WardVerify._leave()
	WardVerify._enter("wudang_spar_song")
	foe = _bm.dummies[0]
	check.call(float(hero.worn_perks.get("all", 0.0)) > 0.0, "baichuan_reaches_the_fight", str(hero.worn_perks))
	WardVerify._face(foe)
	for i in range(4):
		_bm.skill_cooldowns[i] = 3
	hero.qi = 10
	_bm.execute_hero_skill(5, hero.grid_cell, Vector2i.ZERO, true)
	check.call(_bm.skill_cooldowns.slice(0, 4).all(func(c: int) -> bool: return c <= 2) and hero.qi > 10, "baichuan_channel_speeds_the_rest", str(_bm.skill_cooldowns))
	WardVerify._leave()


## 四招真演一遍：伤害一分不差，特效都在第一层、演完收干净；撞晕的跳过一回合，也不说成扣脉
static func _check_animated(check: Callable) -> void:
	var tree := _main.get_tree()
	_gs.reset_to_new_game(false)
	_ms.reset_to_showcase_state(false)
	for sid: String in JianghuArts.SKILLS:
		_ms.learn(sid)
		_ms.equip_skill(sid)
	WardVerify._enter("wudang_spar_song")
	var foe := _bm.dummies[0]
	for sid: String in JianghuArts.SKILLS:
		var idx := _slot(sid)
		_ready_foe(foe)
		WardVerify._face(foe)
		var hp := foe.hp
		var est := int(_bm.estimate_damage(_bm.hero, foe, idx, _bm.hero.grid_cell)["damage"])
		_bm.execute_hero_skill(idx, foe.grid_cell, Vector2i(1, 0), false)
		var saw := false
		var layers := true
		var t0 := Time.get_ticks_msec()
		while _bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 20000:
			for n: VisualInstance3D in _bm.wudang_vfx.find_children("*", "VisualInstance3D", true, false):
				saw = true
				layers = layers and (n is Light3D or n.layers == WaterSystem.LAYER_ABOVE_WATER)
			await tree.process_frame
		for _i in range(240):
			if _bm.wudang_vfx.get_child_count() == 0:
				break
			await tree.process_frame
		check.call(hp - foe.hp == est and saw and layers and _bm.phase != BattleManager.Phase.ANIMATING and _bm.wudang_vfx.get_child_count() == 0, "%s_plays_and_cleans_up" % sid, "%d / %d，剩 %d 个特效" % [hp - foe.hp, est, _bm.wudang_vfx.get_child_count()])

	_ready_foe(foe)
	WardVerify._face(foe)
	_bm.hero.set_grid_cell(Vector2i(7, 5), true)
	foe.set_grid_cell(Vector2i(8, 5), true)
	foe.stun_turns = 1
	foe.stun_by_wall = true
	var said := str(BattleInspectInfo.states(foe, _bm.hero.atk))
	var hero_hp := _bm.hero.hp
	_bm._execute_dummy_turn(foe, true)
	check.call(said.contains("撞晕") and not said.contains("扣死") and not StatusFx.active(foe).has("pulse_lock") and foe.stun_turns == 0 and not foe.stun_by_wall and _bm.hero.hp == hero_hp, "wall_stun_skips_a_turn", said)
	var twice: Array[bool] = []
	for before: Array in [[1, true], [1, false], [0, false]]: # 已经撞晕 / 已经扣死 / 好好的，再撞一次墙
		foe.stun_turns = before[0]
		foe.stun_by_wall = before[1]
		foe.hp = foe.max_hp
		_bm._begin_hero_turn()
		_bm.skill_cooldowns.fill(0)
		_bm.hero.qi = _bm.hero.max_qi
		_bm.hero.set_grid_cell(Vector2i(BattleStage.COLS - 2, 5), true)
		foe.set_grid_cell(Vector2i(BattleStage.COLS - 1, 5), true)
		_bm.execute_hero_skill(_slot("tiebi_kao"), foe.grid_cell, Vector2i(1, 0), true)
		twice.append(foe.stun_turns > 0 and foe.stun_by_wall)
	check.call(twice == [true, false, true], "second_wall_keeps_the_first_cause", str(twice))
	WardVerify._leave()

	# 百川诀十重：装满五格省两成真气；入了师门加得少；没佩剑，剑法不算装着
	_ms.learn(JianghuArts.BAICHUAN)
	_ms.learned_internal_ranks[JianghuArts.BAICHUAN] = 10
	_ms.set_primary_internal(JianghuArts.BAICHUAN, false)
	for sid: String in ["xiewan_hand", "tiebi_kao", "kaibei_hand", "snow_qinggong", "basic_thrust"]:
		_ms.learn(sid)
		_ms.equip_skill(sid)
	var deal := {}
	for how: String in ["散人", "没佩剑", "武当"]:
		var sword: Variant = _gs.equipment_slots.get("weapon")
		if how == "没佩剑":
			_gs.equipment_slots["weapon"] = ""
		var loner := _bm.hero_has_no_sect
		if how == "武当":
			_bm.hero_has_no_sect = func() -> bool: return false
		WardVerify._enter("wudang_spar_song")
		var k := _slot("kaibei_hand")
		deal[how] = [float(_bm.hero.worn_perks.get("all", 0.0)), float(_bm.get_effective_skill_qi_cost(k)) / (float(_bm.skills[k]["qi_cost"]) * _bm.hero.qi_cost_mult)]
		WardVerify._leave()
		_gs.equipment_slots["weapon"] = sword
		_bm.hero_has_no_sect = loner
	check.call(deal["散人"][1] < 0.85 and deal["没佩剑"][1] > 0.95 and deal["没佩剑"][0] < deal["散人"][0] and deal["武当"][0] < deal["散人"][0] and deal["武当"][1] < 0.85, "baichuan_in_a_real_fight", str(deal))


# ------------------------------------------------------------------ 师父

## 走一遍对话：到了选项就按 picks 里的字挑，没写的停在那儿。返回看到的每一页
static func _talk(npc: String, picks: Array) -> Array[String]:
	var seen: Array[String] = []
	if not _dq.open_dialogue_for_npc(npc):
		return seen
	var left := picks.duplicate()
	for _i in range(20):
		if not _dq.is_dialogue_open:
			break
		seen.append("%s.%s" % [_dq.active_dialogue_id, _dq.active_dialogue_node_id])
		if _dq.active_dialogue_choices.is_empty():
			_dq.advance_dialogue()
			continue
		if left.is_empty():
			break
		var want: String = left.pop_front()
		var at := _dq.active_dialogue_choices.find_custom(func(c: Dictionary) -> bool: return str(c["label"]).contains(want))
		if at < 0 or not _dq.select_choice(at):
			seen.append("选不了 " + want)
			break
	_dq.close_dialogue()
	return seen


static func _has_choice(npc: String, label: String) -> bool:
	_dq.open_dialogue_for_npc(npc)
	var ok := false
	while _dq.is_dialogue_open and _dq.active_dialogue_choices.is_empty():
		_dq.advance_dialogue()
	ok = _dq.active_dialogue_choices.any(func(c: Dictionary) -> bool: return str(c["label"]).contains(label))
	_dq.close_dialogue()
	return ok


static func _check_teachers(check: Callable) -> void:
	_reset()
	check.call(_dq.validate_data().is_empty(), "dialogue_data_is_valid", str(_dq.validate_data()))
	# 通背拳：周铁拳四种开场都教，二十两
	var missing: Array[String] = []
	for did: String in ["dlg_ly_zhou_wuguan", "dlg_ly_zhou_done", "dlg_ly_zhou_worry", "dlg_ly_zhou_late"]:
		if not str(_dq.dialogues_by_id[did]["nodes"]["n_teach"]).contains("tongbei_fist"):
			missing.append(did)
	check.call(missing.is_empty(), "zhou_always_teaches_tongbei", str(missing))
	_gs.silver = 19
	_talk("npc_zhou", ["学招", "通背拳"])
	var poor := not _ms.is_learned("tongbei_fist")
	_gs.silver = 25
	_talk("npc_zhou", ["学招", "通背拳"])
	check.call(poor and _ms.is_learned("tongbei_fist") and _gs.silver == 5, "tongbei_costs_twenty", "剩 %d 两" % _gs.silver)
	# 卸腕散手：坐下喝茶
	_talk("npc_ly_pei", ["赶路"])
	var walked := not _ms.is_learned("xiewan_hand")
	_talk("npc_ly_pei", ["坐下", "攥住"])
	check.call(walked and _ms.is_learned("xiewan_hand") and _dq.resolve_dialogue_id_for_npc("npc_ly_pei") == "dlg_ly_pei_again", "pei_teaches_over_tea")
	# 铁臂靠：打赢才教；山上打过照面的，开口不一样
	var greet := _dq.resolve_dialogue_id_for_npc("npc_ly_tiebi")
	_gs.set_flag(JianghuLessons.FLAG_ARENA_WON, true)
	var met := _dq.resolve_dialogue_id_for_npc("npc_ly_tiebi")
	check.call(greet == "dlg_ly_tiebi" and met == "dlg_ly_tiebi_met", "tiebi_remembers_the_arena", "%s / %s" % [greet, met])
	check.call(_bm.is_table_encounter("jianghu_spar_tiebi"), "tiebi_can_be_fought")
	EnemyAI.grant_encounter_victory_rewards("jianghu_spar_tiebi", _gs)
	_talk("npc_ly_tiebi", ["大哥"])
	check.call(_ms.is_learned("tiebi_kao") and _dq.resolve_dialogue_id_for_npc("npc_ly_tiebi") == "dlg_ly_tiebi_again", "tiebi_teaches_the_winner")
	# 百川诀：学识四级才看得懂
	_gs.knowledge_level = 3
	var early := _talk("npc_luoyang_scholar", ["旧稿"])
	_gs.knowledge_level = 4
	_talk("npc_luoyang_scholar", ["旧稿"])
	check.call(str(early).contains("选不了") and _ms.is_learned(JianghuArts.BAICHUAN), "old_papers_need_learning", str(early))


# ------------------------------------------------------------------ 跑腿

static func _check_errands(check: Callable) -> void:
	for lie: bool in [true, false]:
		_reset()
		var name := "lie" if lie else "truth"
		if lie:
			check.call(not _has_choice("npc_zhou", "跑腿"), "no_errand_before_the_road_is_clear")
		_dq.accept_quest("q_bounty_heifeng_road", false)
		_dq.complete_quest("q_bounty_heifeng_road", false)
		if lie:
			_talk("npc_zhou", ["跑腿", "不得空"])
			check.call(_dq.get_quest_status(QUESTS[0]) == DialogueQuestManager.QuestStatus.NOT_STARTED and _has_choice("npc_zhou", "跑腿"), "can_say_no_and_ask_again")
		_talk("npc_zhou", ["跑腿", "书院"])
		check.call(_dq.get_active_step_id(QUESTS[0]) == "ask_scholar" and not _has_choice("npc_zhou", "跑腿"), "zhou_errand_starts_%s" % name)
		_talk("npc_luobo", [])
		check.call(_dq.get_active_step_id(QUESTS[0]) == "ask_scholar", "luobo_waits_his_turn_%s" % name)
		_talk("npc_luoyang_scholar", [])
		check.call(_has_choice("npc_luoyang_scholar", "代抄"), "scholar_goes_back_to_work_%s" % name)
		_talk("npc_zhou", [])
		# 走到一半存一次、读回来
		var saved: Dictionary = JSON.parse_string(JSON.stringify(_dq.export_state()))
		_dq.import_state({})
		_dq.import_state(saved)
		check.call(_dq.get_active_step_id(QUESTS[0]) == "ask_jar", "errand_survives_a_save_%s" % name, _dq.get_active_step_id(QUESTS[0]))
		_talk("npc_luobo", ["颠洒" if lie else "不替你瞒"])
		var slot := _gs.export_save_slot("slot_1", _ms)
		_gs.global_flags.clear()
		_gs.import_save_slot(slot, _ms) # 撒没撒谎也要记得住
		var seen := _talk("npc_zhou", [])
		check.call(not _ms.is_learned("kaibei_hand") and _dq.get_quest_status(QUESTS[0]) == DialogueQuestManager.QuestStatus.COMPLETED and str(seen).contains("dlg_jh_zhou_done_" + name), "zhou_sees_the_jar_%s" % name, str(seen))
	(_main.get("world_router") as WorldRouter).visited_regions["C01_luoyang_city"] = true # 进过城，周铁拳才算回来了
	# 赵镖头：回了洛阳才托人，酒和车钱都办妥了给厚土诀
	check.call(_dq.resolve_dialogue_id_for_npc("npc_escort_zhao") == "dlg_zhao_home_done", "zhao_is_home", _dq.resolve_dialogue_id_for_npc("npc_escort_zhao"))
	_talk("npc_escort_zhao", ["帮忙", "交给我"])
	_talk("npc_zhou", [])
	var half: Dictionary = JSON.parse_string(JSON.stringify(_dq.export_state())) # 酒买了、账没清，存一次
	_dq.import_state({})
	_dq.import_state(half)
	_talk("npc_luoyang_innkeeper", [])
	check.call(_dq.get_active_step_id(QUESTS[1]) == "report" and _has_choice("npc_luoyang_innkeeper", "住店"), "wine_and_debt_are_done", _dq.get_active_step_id(QUESTS[1]))
	_talk("npc_escort_zhao", [])
	check.call(not _ms.is_learned("art_houtu") and _has_choice("npc_escort_zhao", "接你的刀") and _dq.get_quest_status(QUESTS[1]) == DialogueQuestManager.QuestStatus.COMPLETED, "zhao_wants_to_see_first")
	check.call(not _has_choice("npc_escort_zhao", "帮忙") and _has_choice("npc_zhou", "学招"), "everyone_goes_back_to_normal")


# ------------------------------------------------------------------ 打赢主人才教

## 一场切磋从对话里点进去，直接判输赢，退出来等他开口；返回他说的那一段
static func _spar(npc: String, picks: Array, enc: String, win: bool, curtain: bool = false) -> String:
	if not picks.is_empty(): # 空的是已经在对话里点了「再来」
		_talk(npc, picks)
	for _i in range(600):
		if bool(_main.get("in_battle_mode")) and not bool(_main.call("is_battle_transition_locked")):
			break
		await _main.get_tree().process_frame
	if _bm.current_encounter != enc:
		return "没打起来：" + _bm.current_encounter
	_bm.phase = BattleManager.Phase.VICTORY if win else BattleManager.Phase.DEFEAT
	if curtain: # 走真的退场，墨幕拉完他才开口
		_main.call("_on_battle_exit_requested")
		for _i in range(600):
			await _main.get_tree().process_frame
			if _dq.is_dialogue_open:
				break
	else:
		_main.call("_exit_battle_immediate")
		for _i in range(10):
			await _main.get_tree().process_frame
	return _dq.active_dialogue_id if _dq.is_dialogue_open else "没开口"


## 对话已经开着，按字挑一个选项，挑完关掉
static func _pick(label: String) -> bool:
	while _dq.is_dialogue_open and _dq.active_dialogue_choices.is_empty():
		_dq.advance_dialogue()
	var at := _dq.active_dialogue_choices.find_custom(func(c: Dictionary) -> bool: return str(c["label"]).contains(label))
	var ok := at >= 0 and _dq.select_choice(at)
	_dq.close_dialogue()
	return ok


static func _check_duels(check: Callable) -> void:
	NewbieVerify._bind(_main)
	_reset()
	(_main.get("world_router") as WorldRouter).visited_regions["C01_luoyang_city"] = true
	_gs.silver = 500
	check.call(not _talk("npc_zhou", ["学招", "游龙穿云、踏雪", "改天"]).is_empty() and not _ms.is_learned("dragon_pierce"), "good_moves_are_not_for_sale")
	var lost: String = await _spar("npc_zhou", ["学招", "游龙穿云、踏雪", "外头打"], "jianghu_spar_zhou", false)
	check.call(lost == "dlg_jh_zhou_light_lose" and _pick("站") and not _dq.player.controls_locked, "lose_and_come_back", lost)
	# 输了当场点「再来」，接着就能打
	lost = await _spar("npc_zhou", ["学招", "游龙穿云、踏雪", "外头打"], "jianghu_spar_zhou", false, true)
	check.call(lost == "dlg_jh_zhou_light_lose" and not bool(_main.call("is_battle_transition_locked")), "he_talks_after_the_curtain", lost)
	_pick("再来")
	var won: String = await _spar("npc_zhou", [], "jianghu_spar_zhou", true, true)
	check.call(won == "dlg_jh_zhou_light_win" and _pick("游龙") and _ms.is_learned("dragon_pierce") and _gs.silver == 500, "win_then_learn_for_free", won)
	_talk("npc_zhou", ["学招", "踏雪无痕"])
	check.call(_ms.is_learned("snow_qinggong"), "the_other_one_waits")
	# 压箱底的：官道太平了才谈；开碑手还要先跑完腿
	_dq.accept_quest("q_bounty_heifeng_road", false)
	_dq.complete_quest("q_bounty_heifeng_road", false)
	won = await _spar("npc_zhou", ["学招", "压箱底", "周师傅"], "jianghu_spar_zhou_full", true)
	check.call(won == "dlg_jh_zhou_full_win" and _pick("开碑手呢") and not _ms.is_learned("kaibei_hand"), "kaibei_waits_for_the_errand", won)
	_gs.knowledge_level = 3
	_talk("npc_zhou", ["学招", "翠湖剑阵"])
	for step: String in ["ask_scholar", "bring_notice", "ask_jar"]:
		if _dq.get_quest_status(QUESTS[0]) == DialogueQuestManager.QuestStatus.NOT_STARTED:
			_dq.accept_quest(QUESTS[0], false)
		_dq.advance_quest(QUESTS[0], step)
	_dq.complete_quest(QUESTS[0], false)
	_talk("npc_zhou", ["学招", "开碑手"])
	check.call(_ms.is_learned("sword_array_ult") and _ms.is_learned("kaibei_hand"), "then_he_teaches_everything")
	check.call(not _has_choice("npc_zhou", "压箱底"), "nothing_left_to_win")
	# 赵镖头：接得住他的刀，书归你
	_dq.accept_quest(QUESTS[1], false)
	for step: String in ["give_wine", "ask_debt"]:
		_dq.advance_quest(QUESTS[1], step)
	_dq.complete_quest(QUESTS[1], false)
	lost = await _spar("npc_escort_zhao", ["接你的刀", "镖头，请"], "jianghu_spar_zhao", false)
	check.call(lost == "dlg_jh_zhao_lose" and _pick("改日") and not _ms.is_learned("art_houtu"), "zhao_pours_a_drink", lost)
	won = await _spar("npc_escort_zhao", ["接你的刀", "镖头，请"], "jianghu_spar_zhao", true)
	_dq.close_dialogue() # 没听完就走开
	check.call(won == "dlg_jh_zhao_win" and not _ms.is_learned("art_houtu"), "walk_off_before_the_book", won)
	var kept := _gs.export_save_slot("slot_1", _ms)
	_gs.global_flags.clear()
	_gs.import_save_slot(kept, _ms)
	_talk("npc_escort_zhao", [])
	check.call(_ms.is_learned("art_houtu"), "zhao_hands_over_the_book", won)
	_dq.close_dialogue()
	check.call(not _has_choice("npc_escort_zhao", "接你的刀"), "book_is_given_once")
	# 读档以后，上一局没说完的话不带过来
	var jl: JianghuLessons = _main.get("jianghu_lessons")
	jl._after = ["npc_zhou", "dlg_jh_zhou_light_lose"]
	(_main.get("save_manager") as SaveManager).slot_loaded.emit("slot_1")
	jl.on_curtain_finished()
	check.call(not _dq.is_dialogue_open, "loading_forgets_the_old_duel")
	# 空着的格子说得清找谁学
	var page: MartialPage = MartialPage.new()
	page.dq = _dq
	page.martial = _ms
	var hints := PackedStringArray()
	for sid: String in _ms.skills_by_id:
		var h := page.learn_hint(sid)
		if h.contains("要。") or h.contains("，。"):
			hints.append(sid + h)
	check.call(hints.is_empty() and page.learn_hint("dragon_pierce").contains("打赢"), "hints_read_well", str(hints))
	page.free()
	_check_shove(check)
	# 武功越好，主人越难打：同一身本事，赢得一场比一场吃力
	_bm.set_combat_rng_override(-1.0)
	var left := PackedInt32Array()
	for row: Array in [["jianghu_spar_zhou", 2], ["jianghu_spar_tiebi", 4], ["jianghu_spar_zhao", 5], ["jianghu_spar_zhou_full", 7]]:
		for at: int in [int(row[1]), 7]:
			_reset()
			(_main.get("newbie_village") as NewbieVillage).grant_basics()
			_gs.equip_item("weapon", GameStateStore.PRACTICE_SWORD)
			for sid: String in ["tongbei_fist", "xiewan_hand", "dragon_pierce", "snow_qinggong"] if at > 2 else ["basic_thrust"]:
				_ms.learn(sid)
				_ms.equip_skill(sid)
				_ms.learned_skill_ranks[sid] = at
			_ms.learned_internal_ranks["art_tuna_basic"] = at
			var wins := 0
			var hp := 0
			for i in range(20):
				WardVerify._enter(row[0])
				_bm.phase = BattleManager.Phase.ATB_TICK
				NewbieVerify._shuffle_opening(4000 + i)
				if NewbieVerify._simulate():
					wins += 1
					hp += _bm.hero.hp * 100 / _bm.hero.max_hp
				WardVerify._leave()
			if at == int(row[1]):
				check.call(wins >= 8 and hp / maxi(1, wins) <= 90, "fair_fight_%s" % row[0], "%d 重：%d/20 胜，赢时剩 %d%% 气血" % [at, wins, hp / maxi(1, wins)])
			if at == 7:
				left.append(hp / 20)
	_bm.set_combat_rng_override(0.99)
	check.call(left[0] > left[1] and left[1] > left[2] and left[2] > left[3], "better_arts_have_stronger_owners", str(left))


# ------------------------------------------------------------------ 和铁臂散修搭把手

static func _check_spar(check: Callable) -> void:
	# 从对话里点进去，打赢回来，他就肯教
	_reset()
	_ms.reset_to_showcase_state(false)
	for id: String in _ms.learned_skill_ranks.keys():
		if id == "tiebi_kao":
			_ms.learned_skill_ranks.erase(id)
	# 先输一场：不算学成，还能再来
	_main.call("request_encounter_battle", "jianghu_spar_tiebi", true)
	_bm.hero.hp = 1
	_bm.hero.ward = 0
	_bm.phase = BattleManager.Phase.ATB_TICK
	_bm._execute_bandit_turn(_bm.dummies[0], true)
	for _i in range(200):
		if _bm.phase == BattleManager.Phase.DEFEAT:
			break
		_bm.hero.set_grid_cell(_bm.dummies[0].grid_cell - Vector2i(1, 0), true)
		_bm._execute_bandit_turn(_bm.dummies[0], true)
	var lost := _bm.phase == BattleManager.Phase.DEFEAT
	WardVerify._leave()
	check.call(lost and _dq.resolve_dialogue_id_for_npc("npc_ly_tiebi") == "dlg_ly_tiebi" and _has_choice("npc_ly_tiebi", "搭把手") and not _dq.player.controls_locked, "losing_the_spar_teaches_nothing", "%s %s" % [lost, _dq.resolve_dialogue_id_for_npc("npc_ly_tiebi")])
	_talk("npc_ly_tiebi", ["搭把手"])
	for _i in range(600):
		if _main.get("in_battle_mode"):
			break
		await _main.get_tree().process_frame
	var fighting: bool = _main.get("in_battle_mode") and _bm.current_encounter == "jianghu_spar_tiebi"
	check.call(fighting, "talk_leads_to_the_spar", _bm.current_encounter)
	if fighting:
		NewbieVerify._bind(_main)
		_bm.set_simulation_frozen(true)
		_bm.phase = BattleManager.Phase.ATB_TICK
		var won := NewbieVerify._simulate()
		WardVerify._leave()
		check.call(won and _dq.resolve_dialogue_id_for_npc("npc_ly_tiebi") == "dlg_ly_tiebi_teach", "winning_the_spar_counts", _dq.resolve_dialogue_id_for_npc("npc_ly_tiebi"))
	# 刚到洛阳的本事打得过，也不是白送；换上江湖武学更顺手
	_bm.set_combat_rng_override(-1.0)
	for kit: String in ["newbie", "jianghu"]:
		_reset()
		(_main.get("newbie_village") as NewbieVillage).grant_basics()
		if kit == "jianghu":
			for id: String in ["tongbei_fist", "xiewan_hand", JianghuArts.BAICHUAN]:
				_ms.learn(id)
			_ms.equip_skill("tongbei_fist")
			_ms.equip_skill("xiewan_hand")
			_ms.add_sub_internal(JianghuArts.BAICHUAN)
		var wins := 0
		var left := 0
		for i in range(20):
			WardVerify._enter("jianghu_spar_tiebi")
			_bm.phase = BattleManager.Phase.ATB_TICK
			NewbieVerify._shuffle_opening(2000 + i)
			if NewbieVerify._simulate():
				wins += 1
				left += _bm.hero.hp * 100 / _bm.hero.max_hp
			WardVerify._leave()
		check.call(wins >= 12 and left / maxi(1, wins) <= 90, "spar_is_a_fair_fight_%s" % kit, "%d/20 胜，赢时剩 %d%% 气血" % [wins, left / maxi(1, wins)])


## 贴身靠退两格：一格一格退，只剩一格就退一格再撞上
static func _check_shove(check: Callable) -> void:
	_bm.set_encounter("jianghu_spar_zhou_full")
	_bm.restart_battle(true)
	_bm.set_simulation_frozen(true)
	var foe := _bm.dummies[0]
	var sk := EnemyAI.get_skill("zhou_kao")
	var got := []
	for x: int in [4, 1, 0]:
		_bm.hero.set_grid_cell(Vector2i(x, 5), true)
		foe.set_grid_cell(Vector2i(x + 1, 5), true)
		var hit := {}
		_bm._resolve_bandit_hit(foe, _bm.hero, "zhou_kao", sk, Vector2i(-1, 0), hit)
		got.append([_bm.hero.grid_cell.x, bool(hit.get("blocked", false))])
	_bm.set_simulation_frozen(false)
	check.call(got == [[2, false], [0, true], [0, true]], "shoved_one_cell_at_a_time", str(got))
