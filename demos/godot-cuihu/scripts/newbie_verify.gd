class_name NewbieVerify
extends RefCounted

## 看板 #38 无头门禁：--verify-newbie
## 从下船开始把开场剧情（#102）完整走一遍；开局什么都不会、面板和战斗的数一致、中途存读档、旧存档不受影响；
## 再用自动出招模拟，保证只会基础功夫的新手打得过探子和雷彪。

const BASICS := ["qi_channel", "basic_thrust"]
const SIM_FIGHTS := 20
const SCOUT_MIN_WINS := 19
const LEIBIAO_MIN_WINS := 18

static var _main: Node
static var _dq: DialogueQuestManager
static var _bm: BattleManager
static var _cut: CutscenePlayer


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
	_cut = nv.cutscene
	var player: PlayerController = main_node.get("player")
	var ch := (main_node.get("menu_pages") as MenuPages).character_page

	# ---------- 1. 旧存档、工具模式：没接新手任务，翠湖照旧
	check.call(not nv.is_active() and _dq.is_npc_spawned(NewbieVillage.NPC_ENVOY) and not _dq.is_npc_spawned(NewbieVillage.NPC_SCOUT) and _dq.resolve_dialogue_id_for_npc(NewbieVillage.NPC_ZHOU) == "dlg_zhou_intro", "tutorial_off_keeps_old_village")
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

	# ---------- 3. 下船登记，选出身，背上药箱
	_fresh(gs, ms)
	nv.set_process(true)
	var sv: SaveManager = main_node.get("save_manager")
	main_node.call("_begin_new_game")
	check.call(not sv._touched and not sv._dirty and sv._progress_of_current_run() == sv._run_baseline, "fresh_start_does_not_count_as_progress")
	check.call(_cut.is_playing and _cut.scene_id == NewbieVillage.OPENING and nv.current_step() == "land" and _clock(gs) == NewbieVillage.SHICHEN_LANDING, "opens_on_the_jetty")
	check.call(ch.can_switch_origin(), "origin_open_until_you_sign")
	_cut.skip()
	check.call(_cut._waiting == "choice" and _cut._options.size() == gs.origin_order.size(), "five_origins_offered")
	_cut.choose(3)
	_cut.skip()
	check.call(not _cut.is_playing and gs.origin_id == "market_peddler" and not ch.can_switch_origin(), "origin_from_the_register", gs.origin_id)
	check.call(nv.current_step() == "carry_crates" and player.carrying, "crate_on_the_back")
	await _settle(tree)
	check.call(_indicator(NewbieVillage.NPC_ZHAO) == "！" and _indicator(NewbieVillage.NPC_LUOBO) == "" and _dq.is_npc_spawned(NewbieVillage.NPC_ZHAO), "only_current_guide_marked")
	for pid in ["portal_to_heifeng", "portal_to_wudang"]:
		router.interact_portal(_portal(router, pid), true)
		check.call(router.current_region_id == NewbieVillage.REGION_ID and _dq.toast_lbl.text.contains("药箱"), "blocked_" + pid)
	main_node.call("_on_battle_enter_requested")
	check.call(not bool(main_node.call("is_battle_transition_locked")), "dummy_waits_for_sword")
	_dq.open_dialogue_for_npc(NewbieVillage.NPC_LUOBO)
	check.call(_dq.active_dialogue_id == "dlg_newbie_luobo_carry", "luobo_points_the_way")
	_dq.close_dialogue()

	# ---------- 4. 车马场挨打：三种选法都会挨这一下，都走得完
	var at_yard := _dq.export_state()
	var gs_yard := gs.export_save_slot("newbie_verify")
	for pick in range(3):
		_dq.import_state(at_yard)
		gs.import_save_slot(gs_yard)
		check.call(_dq.is_npc_spawned(NewbieVillage.NPC_LUOBO), "luobo_there_%d" % pick)
		_cut.play("cv_yard", "east")
		_cut.skip()
		_cut.choose(pick)
		var hero: CutsceneActor = _cut.actors["hero"]
		var stood: Vector2 = player.get_quad_size()
		hero.set_pose("down")
		check.call(hero.has_prone_art() and player.sprite_mat.get_shader_parameter("albedo_tex") == TextureLoader.load_tex("swordsman_prone_sheet.png") and player.get_quad_size() == CutsceneActor.PRONE_CELL * PlayerController.PIXEL_SIZE, "hero_lies_face_down_%d" % pick)
		hero.set_pose("idle")
		check.call(player.sprite_mat.get_shader_parameter("albedo_tex") != TextureLoader.load_tex("swordsman_prone_sheet.png") and player.get_quad_size() == stood and is_equal_approx(player.sprite_mesh.position.y, PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE), "hero_gets_up_whole_%d" % pick)
		var fell := false
		for s: Dictionary in _cut._steps.slice(_cut.step_index):
			if str(s.get("pose", "")) == "down" and not (_cut.actors[str(s["who"])] as CutsceneActor).has_prone_art():
				check.call(false, "prone_art_" + str(s["who"]))
			if str(s.get("do", "")) == "pose" and str(s.get("who", "")) == "hero" and str(s.get("pose", "")) == "down":
				fell = true
				break
		_cut.skip()
		check.call(fell and not _cut.is_playing and gs.get_flag("cuihu_stand", "") == ["shield", "receipt", "silent"][pick], "knocked_down_%d" % pick)
		check.call(nv.current_step() == "learn_breath" and not player.carrying and _clock(gs) == NewbieVillage.SHICHEN_DUSK and not player.controls_locked, "sent_to_the_stone_%d" % pick)
	await _settle(tree)
	for turn: Array in [["cv_yard", "newbie:delivered"], ["cv_listen", "newbie:learn_breath"]]: # 黑屏里换时辰，压暗和火盆要先收掉
		var dark := 0.0
		var lit: Array[String] = []
		for s: Dictionary in _cut.scenes[turn[0]]["steps"]:
			if s["do"] == "dim":
				dark = float(s["to"]) + float(s.get("time", 0.0)) * float(is_zero_approx(float(s["to"]))) # 黑屏里要一下子收掉，慢慢收不算
			elif s["do"] == "fire":
				lit.erase(str(s["id"]))
				if not bool(s.get("off", false)):
					lit.append(str(s["id"]))
			elif str(s.get("action", "")) == turn[1]:
				break
		check.call(is_zero_approx(dark) and lit.is_empty(), "stage_light_off_before_time_jumps", "%s %.2f %s" % [turn[0], dark, lit])
	var atmo: AtmosphereSystem = main_node.get("atmosphere_system")
	check.call(bool(nv.region_atmosphere(NewbieVillage.REGION_ID)["night"]) and atmo.get_season_name() == "SPRING", "dusk_falls")
	var at_dusk := _dq.export_state()
	var envoy := _entry(NewbieVillage.NPC_ENVOY)
	check.call(not envoy.is_empty() and (envoy["node"] as Node3D).position.x < -7.0, "envoy_waits_on_the_stone")
	player.set_pose(Vector3(-16.3, 0.67, 1.7), 1, 0)
	await tree.physics_frame
	_dq.try_interact_nearby(true)
	check.call(_dq.active_dialogue_id == "dlg_newbie_zhou_early", "zhou_downstairs_answers_e")
	_dq.close_dialogue()
	await _nobody_is_a_ghost(check, "yard")

	# ---------- 5. 听水石学吐纳，第二天茶楼学剑；中途存档读档
	_play("cv_listen")
	check.call(ms.learned_internal_ranks.keys() == ["art_tuna_basic"] and ms.primary_internal_id == "art_tuna_basic" and ms.learned_skill_ranks.keys() == ["qi_channel"], "learned_breath")
	check.call(nv.current_step() == "learn_sword" and _clock(gs) == NewbieVillage.SHICHEN_MORNING and player.position.x < -20.0, "wakes_up_at_zhou_house", str(player.position))
	await _settle(tree)
	var land := main_node.get("village_land") as VillageLand
	check.call(not (land.get_node("VillageWest/CV_Cart") as Node3D).visible and land._cart_col.disabled and not _dq.is_npc_spawned(NewbieVillage.NPC_ZHAO), "zhao_left_in_the_night")
	_enter(BattleManager.ENCOUNTER_TRAINING)
	check.call(_bm._is_gentle_channel() and str(_bm.skills[5]["name"]) == "基础吐纳诀", "starter_breath_is_gentle_and_named", str(_bm.skills[5]["name"]))
	_leave()
	_play("cv_teahouse")
	check.call(ms.learned_skill_ranks.keys() == BASICS and nv.current_step() == "hit_dummy", "learned_sword")
	await _settle(tree)
	var facing_zhou: Array[String] = []
	for spot: Vector3 in [Vector3(4.2, 1.4, -1.0), Vector3(3.9, 1.4, -1.0), Vector3(4.5, 1.4, -1.0)]:
		player.set_pose(spot, 3, 0)
		await tree.physics_frame
		await _settle(tree)
		_press(main_node, KEY_E)
		await tree.process_frame
		facing_zhou.append(_dq.active_dialogue_id if _dq.is_dialogue_open else player.get_state_name())
		_dq.close_dialogue()
	check.call(facing_zhou.all(func(s: String) -> bool: return s == "dlg_newbie_zhou_dummy"), "e_in_front_of_zhou_talks_not_sits", str(facing_zhou))
	player.set_pose(Vector3(2.9, 1.4, -1.2), 2, 0)
	await tree.physics_frame
	await tree.process_frame
	check.call(player.has_native_prompt() and player.action_interact() and player.get_state_name() == "SIT", "stool_still_usable_from_outside")
	player.action_interact()
	var mid_quest := _dq.export_state()
	var mid_arts := ms.export_state()
	_dq.import_state({})
	ms.reset_to_starter_state()
	_dq.import_state(mid_quest)
	ms.import_state(mid_arts)
	check.call(nv.current_step() == "hit_dummy" and ms.learned_skill_ranks.keys().size() == 2 and ms.primary_internal_id == "art_tuna_basic", "resume_mid_tutorial")
	# 改版前的旧档：那时的步骤少，按做完了哪一步接上
	var old_mid: Dictionary = mid_quest.duplicate(true)
	old_mid["quests"][NewbieVillage.QUEST_ID] = {"status": "ACTIVE", "step_index": 3, "completed_steps": ["learn_breath", "learn_sword", "hit_dummy"]}
	_dq.import_state(old_mid)
	check.call(nv.current_step() == "stop_scout", "old_mid_tutorial_save_continues", nv.current_step())
	check.call((_dq.quest_states[NewbieVillage.QUEST_ID]["completed_steps"] as Array).size() == 5, "old_save_shows_earlier_steps_done")
	_dq.import_state(mid_quest)

	# 真的存读一遍档：背着药箱时读一个镖车已经走了、人站在原来车位上的档，再读回来
	sv.save_dir = "user://verify_newbie"
	nv.sync_world()
	var by_cart := Vector2(-13.2, -0.7) # 镖车占着的地方
	player.set_pose(VillageLand.on_ground(by_cart), 0, 0)
	sv.save_slot("slot_1")
	_dq.import_state(at_yard)
	nv.sync_world()
	player.set_pose(NewbieVillage.DOCK, 3, 0)
	sv.save_slot("slot_2")
	check.call(player.carrying and not land._cart_col.disabled, "cart_and_crate_before_load")
	sv.load_slot("slot_1", true)
	check.call(not player.carrying and land._cart_col.disabled and Vector2(player.position.x, player.position.z).distance_to(by_cart) < 0.1, "load_stands_where_the_cart_was", str(player.position))
	sv.load_slot("slot_2", true)
	check.call(player.carrying and not land._cart_col.disabled, "load_puts_crate_back")
	_dq.import_state(at_dusk)
	nv.sync_world()
	sv.save_slot("slot_3")
	check.call(atmo.is_dusk, "dusk_before_load")
	sv.load_slot("slot_1", true)
	check.call(not atmo.is_dusk and nv.current_step() == "hit_dummy", "load_brings_daylight_back")

	# ---------- 6. 木桩，然后桥头的黑衣人
	main_node.call("_on_battle_enter_requested")
	await _wait_battle(tree)
	_bm.set_simulation_frozen(true)
	check.call(_bm.current_encounter == NewbieVillage.ENC_DUMMY and _bm.dummies.size() == 1 and _bm.encounter_locked, "lesson_has_one_dummy")
	check.call(not _bm._get_encounter_label().begins_with("N "), "lesson_label_hides_switch_key")
	check.call(_simulate(), "lesson_dummy_falls")
	check.call(_bm.hud.result_overlay.visible, "lesson_result_shown")
	check.call(not _dq.is_npc_spawned(NewbieVillage.NPC_SCOUT), "scout_not_here_yet")
	_leave()
	await _settle(tree)
	check.call(nv.current_step() == "stop_scout" and _dq.is_npc_spawned(NewbieVillage.NPC_SCOUT) and _indicator(NewbieVillage.NPC_SCOUT) == "！", "scout_appears")
	check.call((_entry(NewbieVillage.NPC_ZHOU)["node"] as Node3D).position.x < -5.0, "zhou_follows_to_the_bridge")
	var was_at: Vector3 = (_main.get("player") as PlayerController).position
	var over: Vector3 = await _main._push_direction(Vector3(-7.4, 0.67, 1.6), Vector2(1.0, 0.0), 120)
	check.call(over.x > -4.5, "zhou_leaves_the_bridge_open", str(over))
	(_main.get("player") as PlayerController).set_pose(was_at, 0, 0)
	_cut.play("cv_bridge", "east")
	_cut.skip()
	_cut.choose(1)
	_cut.skip()
	check.call(not _cut.is_playing and player.position.x > -7.0 and nv.current_step() == "stop_scout", "can_step_back_from_scout")
	check.call(_dq.active_npc_entries.all(func(e: Dictionary) -> bool: return (e["node"] as Node3D).visible), "villagers_back_after_the_scene")
	_cut.play("cv_bridge", "west")
	_cut.skip()
	_cut.choose(0)
	_cut.skip()
	await _wait_battle(tree)
	_bm.set_simulation_frozen(true)
	check.call(_bm.current_encounter == NewbieVillage.ENC_SCOUT and _bm.dummies.size() == 1, "scout_battle_starts")
	_bm.phase = BattleManager.Phase.DEFEAT
	_cut.auto_trigger = true
	_leave()
	_cut.auto_trigger = false
	await _settle(tree)
	check.call((_cut.actors["scout"] as CutsceneActor).has_prone_art(), "prone_art_scout")
	check.call(_cut.scene_id == "cv_scout_lost" and _cut.is_playing, "defeat_scene_plays")
	_cut.skip()
	check.call(nv.current_step() == "stop_scout" and not player.controls_locked, "defeat_lets_you_retry")
	_cut.play("cv_bridge", "east")
	_cut.skip()
	_cut.choose(0)
	_cut.skip()
	await _wait_battle(tree)
	_bm.phase = BattleManager.Phase.VICTORY
	_cut.auto_trigger = true
	_leave()
	_cut.auto_trigger = false
	await _settle(tree)
	check.call(_cut.is_playing and _cut.scene_id == "cv_scout_beaten" and nv.current_step() == "question_scout", "beaten_scout_talks")
	_cut.skip()
	var mp0 := gs.martial_points
	var ag0 := gs.silver
	_cut.choose(0)
	_cut._process(0.01)
	_dq._process(5.0) # 后面几句话慢慢看完
	_cut.skip()
	check.call(not _dq.is_npc_spawned(NewbieVillage.NPC_SCOUT), "scout_gone_the_moment_scene_ends")
	check.call(_dq.toast_panel.visible and _dq.toast_lbl.text.contains("武学点+30"), "reward_toast_stays", _dq.toast_lbl.text)
	check.call(_dq.get_quest_status_name(NewbieVillage.QUEST_ID) == "COMPLETED" and gs.martial_points == mp0 + 30 and gs.silver == ag0 + 40, "tutorial_pays_out")
	check.call(_dq.get_quest_status_name(NewbieVillage.BOUNTY_ID) == "ACTIVE", "bounty_accepted")
	await _settle(tree)
	check.call(not _dq.is_npc_spawned(NewbieVillage.NPC_SCOUT) and not player.controls_locked, "scout_leaves")
	check.call(_dq.resolve_dialogue_id_for_npc(NewbieVillage.NPC_ZHOU) == "dlg_zhou_active", "zhou_back_to_normal")
	check.call((_entry(NewbieVillage.NPC_ZHOU)["node"] as Node3D).position.x < -5.0, "zhou_still_at_the_bridge")
	router.travel_to("T02_heifeng_road_proto", "", true)
	await _settle(tree)
	router.travel_to(NewbieVillage.REGION_ID, "default", true)
	await _settle(tree)
	check.call((_entry(NewbieVillage.NPC_ZHOU)["node"] as Node3D).position.y > 1.0, "zhou_back_upstairs_later")
	nv._zhou_at_bridge = true
	nv.on_save_loaded()
	check.call((_entry(NewbieVillage.NPC_ZHOU)["node"] as Node3D).position.y > 1.0, "zhou_upstairs_after_loading")
	await _nobody_is_a_ghost(check, "after") # 周铁拳这时在茶楼上

	# ---------- 6b. 去武当要先问清风使，再坐罗伯的船；周铁拳不会同时在两处
	check.call(_dq.resolve_dialogue_id_for_npc(NewbieVillage.NPC_LUOBO) == "dlg_luobo_wait" and not router.is_portal_shown(_portal(router, "portal_to_wudang")), "no_boat_before_asking")
	_dq.run_action("mark_world_sects")
	_dq.open_dialogue_for_npc(NewbieVillage.NPC_LUOBO)
	check.call(_dq.active_dialogue_id == "dlg_luobo_sail", "luobo_offers_the_boat")
	_dq.speech.complete_text()
	_dq.select_choice(0)
	for i in range(600):
		if router.current_region_id == "S05_wudang_mountain" and not router.is_transition_busy():
			break
		await tree.process_frame
	check.call(router.current_region_id == "S05_wudang_mountain", "boat_reaches_wudang", router.current_region_id)
	router.travel_to(NewbieVillage.REGION_ID, "from_wudang", true)
	check.call(player.position.distance_to(NewbieVillage.DOCK) < 3.0, "boat_lands_at_the_ferry", str(player.position))
	await _settle(tree)
	router.travel_to("C01_ly_wuguan_yard", "", true)
	await _settle(tree)
	check.call(_dq.is_npc_spawned(NewbieVillage.NPC_PUPIL) and not _dq.is_npc_spawned(NewbieVillage.NPC_ZHOU_LUOYANG), "pupil_minds_the_school")
	gs.advance_shichen(12 * NewbieVillage.LEG_HEALS_DAYS)
	nv.sync_world()
	check.call(_dq.is_npc_spawned(NewbieVillage.NPC_ZHOU_LUOYANG) and not _dq.is_npc_spawned(NewbieVillage.NPC_PUPIL), "zhou_comes_back_to_luoyang")
	var kept := _dq.export_state()
	for row: Array in [["NOT_STARTED", "dlg_ly_zhou_worry"], ["ACTIVE", "dlg_ly_zhou_wuguan"], ["COMPLETED", "dlg_ly_zhou_done"]]:
		var with_bounty := kept.duplicate(true)
		with_bounty["quests"][NewbieVillage.BOUNTY_ID] = {"status": row[0], "step_index": 0, "completed_steps": []}
		_dq.import_state(with_bounty)
		check.call(_dq.resolve_dialogue_id_for_npc(NewbieVillage.NPC_ZHOU_LUOYANG) == row[1], "luoyang_zhou_" + str(row[0]).to_lower())
	# 没做过教学的旧档：进过洛阳，翠湖就没有他了
	_dq.import_state({})
	gs.set_flag(NewbieVillage.FLAG_ZHOU_BACK, false)
	nv.sync_world()
	router.travel_to(NewbieVillage.REGION_ID, "default", true)
	nv.sync_world()
	check.call(not _dq.is_npc_spawned(NewbieVillage.NPC_ZHOU), "old_save_has_one_zhou")
	_dq.import_state(kept)
	gs.set_flag(NewbieVillage.FLAG_ZHOU_BACK, true)
	router.travel_to(NewbieVillage.REGION_ID, "default", true)
	await _settle(tree)
	check.call(not _dq.is_npc_spawned(NewbieVillage.NPC_ZHOU), "zhou_no_longer_in_cuihu")
	router.interact_portal(_portal(router, "portal_to_heifeng"), true)
	check.call(router.current_region_id == "W00_world_map", "road_opens")
	router.travel_to(NewbieVillage.REGION_ID, "default", true)

	# ---------- 7. 后面的招式在哪学
	gs.silver = 19
	check.call(not _dq._execute_dialogue_action(_learn_action("dlg_ly_zhou_wuguan", "tongbei_fist")) and gs.silver == 19, "luoyang_needs_silver")
	gs.silver = 80
	_dq._execute_dialogue_action(_learn_action("dlg_ly_zhou_wuguan", "tongbei_fist"))
	_dq._execute_dialogue_action(_learn_action("dlg_ly_zhou_wuguan", "tongbei_fist"))
	check.call(ms.is_learned("tongbei_fist") and gs.silver == 60, "no_double_charge")
	for sid: String in ["dragon_pierce", "snow_qinggong"]: # 打赢他才教，不收钱
		_dq._execute_dialogue_action(_learn_action("dlg_jh_zhou_light_win", sid))
	check.call(ms.is_learned("dragon_pierce") and ms.is_learned("snow_qinggong") and gs.silver == 60, "luoyang_teaches_two_moves")
	gs.martial_points = 80
	gs.knowledge_level = 2
	_dq.open_dialogue("npc_zhou", "dlg_jh_zhou_full_win")
	var greyed := _dq.active_dialogue_choices.filter(func(c: Dictionary) -> bool: return bool(c.get("disabled", false))).map(func(c: Dictionary) -> String: return str(c["hint"]))
	check.call(greyed == ["学识要到 3"], "zhou_greys_what_you_cannot_learn", str(greyed))
	_dq.close_dialogue()
	_dq._execute_dialogue_action(_learn_action("dlg_zhou_done", "cuihu_sweep"))
	check.call(not _dq._execute_dialogue_action(_learn_action("dlg_jh_zhou_full_win", "sword_array_ult")) and gs.martial_points == 0, "sword_array_needs_knowledge")
	gs.knowledge_level = 3
	_dq._execute_dialogue_action(_learn_action("dlg_jh_zhou_full_win", "sword_array_ult"))
	check.call(ms.learned_skill_ranks.size() == 7, "all_seven_moves_reachable")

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


static func _entry(npc_id: String) -> Dictionary:
	for e in _dq.active_npc_entries:
		if str(e["npc_id"]) == npc_id:
			return e
	return {}


static func _portal(router: WorldRouter, pid: String) -> Dictionary:
	return router.active_portals.filter(func(p: Dictionary) -> bool: return str(p["portal_id"]) == pid)[0]


static func _clock(gs: GameStateStore) -> int:
	return int(gs.world_calendar["shichen_index"])


## 等 NewbieVillage 看见进度变了，把人和东西摆好
static func _settle(tree: SceneTree) -> void:
	for i in range(3):
		await tree.process_frame


## 一场戏从头跳到尾，有选项就选第一个
static func _play(id: String) -> void:
	_cut.play(id)
	for i in range(6):
		if not _cut.is_playing:
			return
		_cut.skip()
		if _cut._waiting == "choice":
			_cut.choose(0)


## 走真实的按键分发，玩家控制器和对话系统谁接到都行
static func _press(main_node: Node, key: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = pressed
		main_node.get_viewport().push_input(ev)


static func _learn_action(dialogue_id: String, move_id: String) -> Dictionary:
	for node: Dictionary in _dq.dialogues_by_id[dialogue_id]["nodes"].values():
		for ch: Dictionary in node.get("choices", []):
			if ch.get("action") is Dictionary and str(ch["action"].get("learn", "")) == move_id:
				return ch["action"]
	return {}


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


## 从四面朝每个在场的人走过去，谁都不能穿过去；藏起来的人、和主角叠着的人不挡路
static func _nobody_is_a_ghost(check: Callable, at: String) -> void:
	var player: PlayerController = _main.get("player")
	var tree := _main.get_tree()
	var back := player.position
	var people: Array[Node3D] = []
	for e: Dictionary in _dq.active_npc_entries:
		people.append(e["node"])
	var ghosts := await SolidPersonVerify.ghosts(_main, people)
	check.call(people.size() >= 5 and ghosts.is_empty(), "nobody_is_a_ghost_" + at, "%d, %s" % [people.size(), ghosts])
	# 叠在一起时不挡，走得开；走开之后又挡
	var entry := _entry(NewbieVillage.NPC_LUOBO) if _dq.is_npc_spawned(NewbieVillage.NPC_LUOBO) else _dq.active_npc_entries[0]
	var body: StaticBody3D = entry["body"]
	player.set_pose((entry["node"] as Node3D).position, 0, 0)
	await tree.physics_frame
	await tree.physics_frame
	check.call(body.collision_layer == 0, "overlap_lets_you_out_" + at)
	player.set_pose(back, 0, 0)
	await tree.physics_frame
	await tree.physics_frame
	check.call(body.collision_layer != 0, "solid_again_" + at)
	(entry["node"] as Node3D).visible = false
	check.call(body.collision_layer == 0, "hidden_people_do_not_block_" + at)
	(entry["node"] as Node3D).visible = true


## 实机截图：--capture-newbie=<png>,<演出 id>,<台词里的几个字>[,选第几项]
## 演出按真实速度往下走（台词自动翻页），说到那句就截。空着台词就截第一个选项。
static func capture(main_node: Node, out_path: String, scene: String, words: String, pick: int) -> void:
	_bind(main_node)
	var tree := main_node.get_tree()
	var nv: NewbieVillage = main_node.get("newbie_village")
	_cut = nv.cutscene
	_fresh(main_node.get("game_state"), main_node.get("martial_meridian_system"))
	nv.start_new_game()
	var before: Array = {"cv_landing": [], "cv_yard": ["land"], "cv_listen": ["land", "carry_crates"], "cv_teahouse": ["land", "carry_crates", "learn_breath"],
		"cv_bridge": ["land", "carry_crates", "learn_breath", "learn_sword", "hit_dummy"], "cv_scout_beaten": ["land", "carry_crates", "learn_breath", "learn_sword", "hit_dummy", "stop_scout"], "heifeng_robbery": ["land", "carry_crates", "learn_breath", "learn_sword", "hit_dummy", "stop_scout"], "cv_scout_lost": ["land", "carry_crates", "learn_breath", "learn_sword", "hit_dummy"]}[scene]
	if not before.is_empty():
		_cut.skip()
		_cut.choose(0)
		_cut.skip()
		for step: String in before:
			_dq.advance_quest(NewbieVillage.QUEST_ID, step)
		if scene == "heifeng_robbery":
			(main_node.get("world_router") as WorldRouter).travel_to("T02_heifeng_road_proto", "", true)
			await _settle(tree)
		nv.sync_world()
		_cut.play(scene, "east")
	for i in range(6000):
		await tree.process_frame
		if _cut._waiting == "choice":
			if words == "":
				break
			_cut.choose(pick)
		elif _cut._waiting == "say":
			var said := words != "" and str(_cut._last_say.get("text", "")).contains(words)
			if said:
				for j in range(50):
					await tree.process_frame
				_cut.ui.view.complete_text()
				break
			_cut.advance()
	for i in range(30):
		await tree.process_frame
	main_node.call("_save_screenshot", out_path)
	tree.quit(0)


## 录像（--capture-newbie-film=<演出 id>[:west][,<依次选第几项>…]）：翠湖和黑风官道的戏，对白自动翻，切进战斗就停
## godot --path <工程> --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -- --capture-newbie-film=cv_yard,1
static func film(main_node: Node, spec: String) -> void:
	_bind(main_node)
	var tree := main_node.get_tree()
	var arg := spec.split(",")
	var side := "west" if arg[0].ends_with(":west") else "east"
	arg[0] = arg[0].trim_suffix(":west")
	var picks := Array(arg.slice(1)).map(func(s: String) -> int: return int(s) - 1)
	var nv: NewbieVillage = main_node.get("newbie_village")
	_cut = nv.cutscene
	_fresh(main_node.get("game_state"), main_node.get("martial_meridian_system"))
	nv.start_new_game()
	if arg[0] != "cv_landing":
		_cut.skip()
		_cut.choose(0)
		_cut.skip()
		var steps: Array[String] = ["land", "carry_crates", "learn_breath", "learn_sword", "hit_dummy", "stop_scout"]
		var need: int = {"cv_yard": 1, "cv_listen": 2, "cv_teahouse": 3, "cv_bridge": 5, "cv_scout_lost": 5}.get(arg[0], 6)
		for step: String in steps.slice(0, need):
			_dq.advance_quest(NewbieVillage.QUEST_ID, step)
		if arg[0].begins_with("heifeng"):
			(main_node.get("game_state") as GameStateStore).set_flag(EscortFate.FLAG_MISSED, arg[0].begins_with("heifeng_toll"))
			if arg[0].begins_with("heifeng_toll"): # 错过镖车是出村以后的事，赵镖头才会回洛阳
				_dq.complete_quest(NewbieVillage.QUEST_ID, false)
			var road := main_node.get("world_router") as WorldRouter
			road.travel_to("T02_heifeng_road_proto", "from_" + side, true)
			if arg[0] in ["heifeng_rescue", "heifeng_toll_won"]:
				road.active_region_script_ref.call("set_encounter_cleared", "enc_bandit_heifeng_squad", true)
			await _settle(tree)
		nv.sync_world()
		var from: Dictionary = {"cv_yard": Vector2(-7.6, 1.7), "cv_listen": Vector2(-9.6, -4.5), "cv_bridge": Vector2(-10.8, 1.4) if side == "west" else Vector2(-7.3, 1.2), "cv_teahouse": Vector2(3.0, -0.7)} # 从走近开演的地方起步，不录远路
		if from.has(arg[0]):
			var at: Vector2 = from[arg[0]]
			(main_node.get("player") as PlayerController).set_pose(Vector3(at.x, 1.4 if arg[0] == "cv_teahouse" else VillageGround.height(at), at.y), 2, 0)
		_cut.play(arg[0], side)
	while _cut.is_playing and not bool(main_node.get("in_battle_mode")):
		_cut.auto_play = true
		await tree.process_frame
		if _cut._waiting == "choice":
			await tree.create_timer(1.6).timeout
			_cut.choose(clampi(picks.pop_front() if not picks.is_empty() else 0, 0, _cut._options.size() - 1))
	await tree.create_timer(1.6).timeout
	tree.quit(0)
