class_name NewbieVerify
extends RefCounted

## 看板 #38 无头门禁：--verify-newbie
## 从零开始把翠湖新手村完整走一遍；开局什么都不会、面板和战斗的数一致、中途存读档、旧存档不受影响；
## 再用自动出招模拟，保证只会基础功夫的新手打得过探子和雷彪。

const BASICS := ["qi_channel", "basic_thrust"]
const SIM_FIGHTS := 20
const SCOUT_MIN_WINS := 19
const LEIBIAO_MIN_WINS := 18

static var _main: Node
static var _dq: DialogueQuestManager
static var _bm: BattleManager


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[NEWBIE_OK] %s %s" % [label, detail])
		else:
			print("[NEWBIE_FAIL] %s FAILED %s" % [label, detail])
			failures.append(label)

	_bind(main_node)
	var nv: NewbieVillage = main_node.get("newbie_village")
	var gs: GameStateStore = main_node.get("game_state")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var router: WorldRouter = main_node.get("world_router")
	var player: PlayerController = main_node.get("player")
	var ch := (main_node.get("menu_pages") as MenuPages).character_page

	# ---------- 1. 旧存档、工具模式：没接新手任务，翠湖照旧
	check.call(not nv.is_active() and _dq.active_npc_entries.size() == 2 and _dq.resolve_dialogue_id_for_npc(NewbieVillage.NPC_ZHOU) == "dlg_zhou_intro", "tutorial_off_keeps_old_village")
	var old_save := ms.export_state()
	_dq.import_state({})
	nv.set_process(false)

	# ---------- 2. 开局什么都不会，面板和战斗一致
	_fresh(gs, ms)
	check.call(ms.learned_internal_ranks.is_empty() and ms.learned_skill_ranks.is_empty() and ms.primary_internal_id == "" and ms.equipped_skill_ids.is_empty(), "new_hero_knows_nothing")
	check.call(not gs.inventory_items.has("基础吐纳心法"), "no_breath_manual_in_bag")
	check.call(not bool(ms.apply_preset(1).get("ok", true)), "blank_preset_refuses")
	var blank := ms.export_state()
	ms.reset_to_showcase_state()
	ms.import_state(blank)
	check.call(ms.primary_internal_id == "" and ms.learned_skill_ranks.is_empty() and ms.equipped_skill_ids.is_empty(), "blank_hero_survives_save_load")
	ms.import_state(old_save)
	check.call(ms.learned_internal_ranks.size() == 5 and ms.learned_skill_ranks.size() == ms.skill_order.size() and ms.primary_internal_id == "art_wudang_chunyang", "old_save_keeps_its_arts")
	for kit in ["blank", "showcase"]:
		_fresh(gs, ms)
		if kit == "showcase":
			ms.reset_to_showcase_state()
		_enter(BattleManager.ENCOUNTER_TRAINING)
		var d := ms.compute_derived_stats(gs)
		check.call(_bm.hero.max_hp == int(d["max_hp"]) and _bm.hero.hp == _bm.hero.max_hp and _bm.hero.atk == int(d["atk"]) and _bm.hero.max_qi == int(d["max_qi"]), "battle_stats_match_panel_" + kit, "hp=%d" % _bm.hero.max_hp)
		if kit == "blank":
			check.call(not _bm.select_skill(0) and not bool(_bm.execute_hero_skill(3, Vector2i(8, 5))["executed"]), "unlearned_moves_locked")
			check.call(_bm.hud.skill_slots.all(func(s: BattleSkillSlot) -> bool: return not s.is_learned), "unlearned_slots_empty")
		_leave()
	await tree.process_frame

	# ---------- 3. 开场：清风使先开口，学吐纳
	_fresh(gs, ms)
	nv.set_process(true)
	var sv: SaveManager = main_node.get("save_manager")
	main_node.call("_begin_new_game")
	check.call(not sv._touched and not sv._dirty and sv._progress_of_current_run() == sv._run_baseline, "fresh_start_does_not_count_as_progress")
	check.call(_dq.is_dialogue_open and _dq.active_dialogue_npc_id == NewbieVillage.NPC_ENVOY and nv.current_step() == "learn_breath", "envoy_opens_the_game")
	check.call(ch.can_switch_origin(), "origin_still_switchable_during_tutorial")
	_dq.close_dialogue()
	check.call(_indicator(NewbieVillage.NPC_ENVOY) == "！" and _indicator(NewbieVillage.NPC_ZHOU) == "", "only_current_guide_marked")
	for pid in ["portal_to_heifeng", "portal_to_wudang"]:
		var portal: Dictionary = router.active_portals.filter(func(p: Dictionary) -> bool: return str(p["portal_id"]) == pid)[0]
		router.interact_portal(portal, true)
		check.call(router.current_region_id == NewbieVillage.REGION_ID and _dq.toast_lbl.text.contains("出村"), "blocked_" + pid)
	main_node.call("_on_battle_enter_requested")
	check.call(not bool(main_node.call("is_battle_transition_locked")), "dummy_waits_for_sword")
	_dq.open_dialogue_for_npc(NewbieVillage.NPC_ZHOU)
	check.call(_dq.active_dialogue_id == "dlg_newbie_zhou_early", "zhou_sends_you_to_envoy")
	_dq.close_dialogue()
	_talk(NewbieVillage.NPC_ENVOY)
	check.call(ms.learned_internal_ranks.keys() == ["art_tuna_basic"] and ms.primary_internal_id == "art_tuna_basic" and ms.learned_skill_ranks.keys() == ["qi_channel"], "learned_breath")
	_dq.close_dialogue()
	_enter(BattleManager.ENCOUNTER_TRAINING)
	check.call(_bm._is_gentle_channel() and str(_bm.skills[5]["name"]) == "基础吐纳诀", "starter_breath_is_gentle_and_named", str(_bm.skills[5]["name"]))
	_leave()

	# ---------- 4. 周铁拳教剑，中途存档读档
	var facing_zhou: Array[String] = []
	for spot: Vector3 in [Vector3(4.2, 1.4, -1.0), Vector3(3.9, 1.4, -1.0), Vector3(4.5, 1.4, -1.0)]:
		player.set_pose(spot, 3, 0)
		await tree.physics_frame
		await tree.process_frame
		await tree.process_frame
		_press(main_node, KEY_E)
		await tree.process_frame
		facing_zhou.append(_dq.active_dialogue_id if _dq.is_dialogue_open else player.get_state_name())
		_dq.close_dialogue()
	check.call(facing_zhou.all(func(s: String) -> bool: return s == "dlg_newbie_zhou_teach"), "e_in_front_of_zhou_talks_not_sits", str(facing_zhou))
	player.set_pose(Vector3(2.9, 1.4, -1.2), 2, 0)
	await tree.physics_frame
	await tree.process_frame
	check.call(player.has_native_prompt() and player.action_interact() and player.get_state_name() == "SIT", "stool_still_usable_from_outside")
	player.action_interact()
	_talk(NewbieVillage.NPC_ZHOU)
	check.call(ms.learned_skill_ranks.keys() == BASICS and nv.current_step() == "hit_dummy", "learned_sword")
	var mid_quest := _dq.export_state()
	var mid_arts := ms.export_state()
	_dq.import_state({})
	ms.reset_to_starter_state()
	_dq.import_state(mid_quest)
	ms.import_state(mid_arts)
	check.call(nv.current_step() == "hit_dummy" and ms.learned_skill_ranks.keys().size() == 2 and ms.primary_internal_id == "art_tuna_basic", "resume_mid_tutorial")

	# ---------- 5. 木桩
	main_node.call("_on_battle_enter_requested")
	await _wait_battle(tree)
	_bm.set_simulation_frozen(true)
	check.call(_bm.current_encounter == NewbieVillage.ENC_DUMMY and _bm.dummies.size() == 1 and _bm.encounter_locked, "lesson_has_one_dummy")
	check.call(not _bm._get_encounter_label().begins_with("N "), "lesson_label_hides_switch_key")
	check.call(_simulate(), "lesson_dummy_falls")
	check.call(_bm.hud.result_overlay.visible, "lesson_result_shown")
	_leave()
	check.call(nv.current_step() == "report_zhou", "dummy_win_advances")
	await tree.process_frame

	# ---------- 6. 探子
	check.call(not _dq.is_npc_spawned(NewbieVillage.NPC_SCOUT), "scout_not_here_yet")
	_talk(NewbieVillage.NPC_ZHOU)
	await tree.process_frame
	await tree.process_frame
	check.call(nv.current_step() == "stop_scout" and _dq.is_npc_spawned(NewbieVillage.NPC_SCOUT) and _indicator(NewbieVillage.NPC_SCOUT) == "！", "scout_appears")
	player.set_pose(Vector3(-7.3, 0.67, 2.6), 1, 0)
	check.call(str(_dq.get_nearest_interactable().get("id", "")) == NewbieVillage.NPC_SCOUT, "scout_comes_before_wudang_exit")
	_near_scout(player)
	await tree.process_frame
	await tree.process_frame
	check.call(_dq.active_dialogue_id == "dlg_newbie_scout_meet", "scout_talks_when_you_come_near")
	_dq.select_choice(0) if not _dq.active_dialogue_choices.is_empty() else _dq.advance_dialogue()
	_dq.select_choice(0)
	await _wait_battle(tree)
	_bm.set_simulation_frozen(true)
	check.call(_bm.current_encounter == NewbieVillage.ENC_SCOUT and _bm.dummies.size() == 1, "scout_battle_starts")
	_bm.phase = BattleManager.Phase.DEFEAT
	_leave()
	await tree.process_frame
	await tree.process_frame
	check.call(nv.current_step() == "stop_scout" and not _dq.is_dialogue_open and not player.controls_locked, "defeat_lets_you_retry")
	_dq.open_dialogue_for_npc(NewbieVillage.NPC_SCOUT)
	_dq.advance_dialogue()
	_dq.select_choice(0)
	await _wait_battle(tree)
	_bm.phase = BattleManager.Phase.VICTORY
	_leave()
	check.call(_dq.active_dialogue_id == "dlg_newbie_scout_beaten", "beaten_scout_talks")
	# 探子在场时读一个已经不在教学中的档，他不能留在桥头
	var beaten := _dq.export_state()
	_dq.import_state({})
	check.call(not _dq.is_npc_spawned(NewbieVillage.NPC_SCOUT), "loading_old_save_removes_scout")
	_dq.import_state(beaten)
	check.call(_dq.is_npc_spawned(NewbieVillage.NPC_SCOUT), "loading_mid_save_brings_scout_back")
	_dq.close_dialogue()
	_dq.open_dialogue_for_npc(NewbieVillage.NPC_SCOUT)
	var mp0 := gs.martial_points
	var ag0 := gs.silver
	_dq.advance_dialogue()
	_dq.select_choice(0)
	check.call(_dq.toast_lbl.text.contains("武学点+60"), "reward_toast_stays", _dq.toast_lbl.text)
	_dq.advance_dialogue()
	check.call(_dq.get_quest_status_name(NewbieVillage.QUEST_ID) == "COMPLETED" and gs.martial_points == mp0 + 60 and gs.silver == ag0 + 40, "tutorial_pays_out")
	check.call(_dq.get_quest_status_name(NewbieVillage.BOUNTY_ID) == "ACTIVE" and not ch.can_switch_origin(), "bounty_accepted_and_origin_locked")
	check.call(not _dq.is_npc_spawned(NewbieVillage.NPC_SCOUT) and not player.controls_locked, "scout_leaves")
	check.call(_dq.resolve_dialogue_id_for_npc(NewbieVillage.NPC_ZHOU) == "dlg_zhou_active", "zhou_back_to_normal")
	var west: Dictionary = router.active_portals.filter(func(p: Dictionary) -> bool: return str(p["portal_id"]) == "portal_to_heifeng")[0]
	router.interact_portal(west, true)
	check.call(router.current_region_id == "T02_heifeng_road_proto", "road_opens")
	router.travel_to(NewbieVillage.REGION_ID, "default", true)

	# ---------- 7. 后面的招式在哪学
	gs.silver = 59
	check.call(not _dq._execute_dialogue_action(_learn_action("dlg_ly_zhou_wuguan", "dragon_pierce")) and gs.silver == 59, "luoyang_needs_silver")
	gs.silver = 200
	_dq._execute_dialogue_action(_learn_action("dlg_ly_zhou_wuguan", "dragon_pierce"))
	_dq._execute_dialogue_action(_learn_action("dlg_ly_zhou_wuguan", "snow_qinggong"))
	check.call(ms.is_learned("dragon_pierce") and ms.is_learned("snow_qinggong") and gs.silver == 60, "luoyang_teaches_two_moves")
	_dq._execute_dialogue_action(_learn_action("dlg_ly_zhou_wuguan", "snow_qinggong"))
	check.call(gs.silver == 60, "no_double_charge")
	gs.martial_points = 380
	gs.knowledge_level = 2
	_dq.open_dialogue("npc_zhou", "dlg_zhou_done")
	_dq.active_dialogue_node_id = "n_teach"
	_dq._render_current_dialogue_node()
	var greyed := _dq.active_dialogue_choices.filter(func(c: Dictionary) -> bool: return bool(c.get("disabled", false))).map(func(c: Dictionary) -> String: return str(c["hint"]))
	check.call(greyed == ["学识要到 3"], "zhou_greys_what_you_cannot_learn", str(greyed))
	_dq.close_dialogue()
	_dq._execute_dialogue_action(_learn_action("dlg_zhou_done", "cuihu_sweep"))
	check.call(not _dq._execute_dialogue_action(_learn_action("dlg_zhou_done", "sword_array_ult")) and gs.martial_points == 300, "sword_array_needs_knowledge")
	gs.knowledge_level = 3
	_dq._execute_dialogue_action(_learn_action("dlg_zhou_done", "sword_array_ult"))
	check.call(ms.learned_skill_ranks.size() == 6 and gs.martial_points == 0, "all_six_moves_reachable")

	_dq.open_dialogue("npc_zhou", "dlg_ly_zhou_wuguan")
	_dq.speech.complete_text()
	_dq.speech.tick(1.0)
	_press(main_node, KEY_4)
	check.call(not _dq.is_dialogue_open, "fourth_choice_has_a_key")
	var sm: SectManager = main_node.get("sect_manager")
	var director: SectStoryDirector = main_node.get("sect_story_director")
	gs.set_morality(15)
	sm.pass_trial("wudang")
	var joined := director.try_join("wudang")
	check.call(bool(joined["ok"]) and ms.is_learned("art_wudang_chunyang") and (joined["pages"] as Array).size() == 2, "wudang_teaches_its_art")

	# ---------- 8. 数值：只会基础功夫的新手打得过
	_fresh(gs, ms)
	nv.grant_basics()
	for row: Array in [[NewbieVillage.ENC_SCOUT, SCOUT_MIN_WINS], [BattleManager.ENCOUNTER_BANDITS, LEIBIAO_MIN_WINS]]:
		var wins := 0
		var hp_left := 0
		for i in range(SIM_FIGHTS):
			_enter(str(row[0]))
			_shuffle_opening(1000 + i)
			if _simulate():
				wins += 1
				hp_left += _bm.hero.hp
			_leave()
		check.call(wins >= int(row[1]), "beginner_beats_" + str(row[0]), "%d/%d 胜，赢的平均剩 %d 气血" % [wins, SIM_FIGHTS, hp_left / maxi(1, wins)])

	if failures.is_empty():
		print("[NEWBIE_VERIFY_PASS] All %d newbie village checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		push_error("[NEWBIE_VERIFY_FAIL] " + str(failures))
		tree.quit(1)


static func _bind(main_node: Node) -> void:
	_main = main_node
	_dq = main_node.get("dialogue_quest_manager")
	_bm = main_node.get("battle_manager")


static func _fresh(gs: GameStateStore, ms: MartialMeridianSystem) -> void:
	gs.reset_to_new_game()
	ms.reset_to_starter_state()
	_dq.import_state({})


static func _indicator(npc_id: String) -> String:
	for e in _dq.active_npc_entries:
		if str(e["npc_id"]) == npc_id:
			return (e["indicator_label"] as Label3D).text
	return "?"


## 从头聊到尾，有选项就选第一个
static func _talk(npc_id: String) -> void:
	_dq.open_dialogue_for_npc(npc_id)
	for i in range(12):
		if not _dq.is_dialogue_open:
			return
		_dq.advance_dialogue()


## 走真实的按键分发，玩家控制器和对话系统谁接到都行
static func _press(main_node: Node, key: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = pressed
		main_node.get_viewport().push_input(ev)


static func _learn_action(dialogue_id: String, move_id: String) -> Dictionary:
	for ch: Dictionary in _dq.dialogues_by_id[dialogue_id]["nodes"]["n_teach"]["choices"]:
		if ch.get("action") is Dictionary and str(ch["action"].get("learn", "")) == move_id:
			return ch["action"]
	return {}


static func _near_scout(player: PlayerController) -> void:
	player.set_pose(Vector3(-7.7, 0.67, 3.2), 1, 0)


static func _wait_battle(tree: SceneTree) -> void:
	for i in range(600):
		if bool(_main.get("in_battle_mode")):
			break
		await tree.process_frame
	# 等墨幕落完，才能马上退出或再进
	for i in range(600):
		if not bool(_main.call("is_battle_transition_locked")):
			return
		await tree.process_frame


static func _enter(encounter_id: String) -> void:
	_bm.set_encounter(encounter_id)
	_main.call("_enter_battle_immediate", false)
	_bm.set_simulation_frozen(true)


static func _leave() -> void:
	_main.call("_exit_battle_immediate")
	_bm.set_encounter(BattleManager.ENCOUNTER_TRAINING)


## 打乱开局站位和行动条，每场才是不同的仗
static func _shuffle_opening(seed_value: int) -> void:
	seed(seed_value) # 暴击、闪避走全局随机
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for u in _bm.all_units:
		u.atb = rng.randf_range(0.0, BattleUnit.ATB_MAX * 0.8)
		var occ := _bm.get_occupied_cells(u)
		for attempt in range(20):
			var cell := u.grid_cell + Vector2i(rng.randi_range(-2, 2), rng.randi_range(-2, 2))
			if BattleStage.is_in_bounds(cell) and not occ.has(cell):
				u.set_grid_cell(cell, true)
				break


## 双方自动出招直到分出胜负；只推进 ATB，不播动画
static func _simulate() -> bool:
	for tick in range(40000):
		match _bm.phase:
			BattleManager.Phase.VICTORY:
				return true
			BattleManager.Phase.DEFEAT:
				return false
			BattleManager.Phase.PLAYER_TURN:
				_bm._run_auto_ai_step(true)
			BattleManager.Phase.ATB_TICK:
				var ready: BattleUnit = null
				for u in _bm.all_units:
					if u.is_alive:
						u.atb = minf(BattleUnit.ATB_MAX, u.atb + float(u.spd) * BattleManager.ATB_BASE_RATE / 60.0)
						if u.atb >= BattleUnit.ATB_MAX and ready == null:
							ready = u
				if ready == null:
					continue
				if ready.is_player:
					_bm._begin_hero_turn()
				elif ready.unit_kind == "bandit":
					_bm._execute_bandit_turn(ready, true)
				else:
					_bm._execute_dummy_turn(ready, true)
	return false


## 实机截图：--capture-newbie=<png>,<opening|sword|dummy|scout|battle|beaten>
static func capture(main_node: Node, out_path: String, view: String) -> void:
	_bind(main_node)
	var tree := main_node.get_tree()
	var nv: NewbieVillage = main_node.get("newbie_village")
	var player: PlayerController = main_node.get("player")
	_fresh(main_node.get("game_state"), main_node.get("martial_meridian_system"))
	nv.start_new_game()
	if view != "opening":
		_dq.close_dialogue()
		_talk(NewbieVillage.NPC_ENVOY)
		player.set_pose(Vector3(3.2, 1.4, -1.6), 2, 0)
		if view != "sword":
			_talk(NewbieVillage.NPC_ZHOU)
	match view:
		"sword":
			_dq.open_dialogue_for_npc(NewbieVillage.NPC_ZHOU)
			_dq.advance_dialogue()
			_dq.advance_dialogue()
		"dummy":
			main_node.call("_on_battle_enter_requested")
			await _wait_battle(tree)
			while _bm.phase != BattleManager.Phase.PLAYER_TURN:
				await tree.process_frame
		"scout", "battle", "beaten":
			_dq.advance_quest(NewbieVillage.QUEST_ID, "hit_dummy")
			_talk(NewbieVillage.NPC_ZHOU)
			_near_scout(player)
			for i in range(4):
				await tree.process_frame
			if view == "battle":
				_dq.advance_dialogue()
				_dq.select_choice(0)
				await _wait_battle(tree)
				while _bm.phase != BattleManager.Phase.PLAYER_TURN:
					await tree.process_frame
				_bm.select_skill(0)
			elif view == "beaten":
				_dq.close_dialogue()
				_dq.advance_quest(NewbieVillage.QUEST_ID, "stop_scout")
				_dq.open_dialogue_for_npc(NewbieVillage.NPC_SCOUT)
				_dq.advance_dialogue()
	if view in ["opening", "sword", "scout", "beaten"]:
		main_node.call("_snap_camera_to_preset", 0)
	for i in range(30): # 等镜头和界面落定
		await tree.process_frame
	main_node.call("_save_screenshot", out_path)
	tree.quit(0)
