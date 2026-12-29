class_name WudangSectVerify
extends RefCounted

## 看板 #15（含 #23 #24）无头门禁：--verify-wudang-sect
## 在主场景里真实走一遍武当门派内容：进山 → 接师姐三招（上山暗考的演出由 --verify-wudang-story 走）→ 拜师 → 执法弟子派差 →
## 设施日常小抉择 → 门规受罚与静室思过 → 晋升 → 《真武大典》登册 → 次日开擂三日 → 查线索 → 当堂对质（昌盛 / 衰落两条线）→
## 丹方福利 → 出师大考（含失败重考）→ 叛师与自废心法赎罪 → 存档往返与脏档。

const SID := "wudang"
const REGION := "S05_wudang_mountain"
const BACK := "S05_wudang_mountain"
const ALCHEMY := "S05_wudang_alchemy"
const GATE := "npc_wudang_disciple"
const MASTER := "npc_wudang_qingxu"
const HALL := "S05_wudang_hall"
const ENFORCER := "npc_wudang_song"
const STEWARD := "npc_wudang_songhe"
const SENIOR := "npc_wudang_shen"
const FRAMEWORK_SCRIPTS := [
	"res://scripts/sect_story_director.gd",
	"res://scripts/sect_manager.gd",
]


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[WDSECT_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[WDSECT_FAIL] " + msg)
			failures.append(msg)

	var dir: SectStoryDirector = main_node.get("sect_story_director")
	var sm: SectManager = main_node.get("sect_manager")
	var dq: DialogueQuestManager = main_node.get("dialogue_quest_manager")
	var router: WorldRouter = main_node.get("world_router")
	var gs: GameStateStore = main_node.get("game_state")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")

	# ---------- 1. 接入与数据
	check.call(dir != null and dir.is_inside_tree(), "main_scene_has_story_director")
	check.call(dir != null and dir.content.has(SID), "sect_content_loaded")
	var derrs := dir.validate_data()
	check.call(derrs.is_empty(), "sect_content_valid", str(derrs))
	var qerrs := dq.validate_data()
	check.call(qerrs.is_empty(), "dialogues_valid_with_wudang_npcs", str(qerrs))
	check.call(gs.has_save_provider("sect") and gs.has_save_provider("sect_story"), "save_providers_registered")

	var hard := []
	for f in FRAMEWORK_SCRIPTS:
		var src := FileAccess.get_file_as_string(f)
		if src.contains('"%s"' % SID) or src.contains("武当") or src.is_empty():
			hard.append(f.get_file())
	check.call(hard.is_empty(), "no_hardcoded_sect_in_content_engine", str(hard))

	var bad_errs := _bad_content_errors(dir)
	var expect := ["unknown encounter", "hunt chance", "hunt lose_silver_pct", "unreachable", "no verdict catches", "unknown scene", "认不出条件", "npc_spots bad region", "exceeds 45", "not in region facility_anchors", "has no content"]
	var miss := []
	for k in expect:
		var hit := false
		for e in bad_errs:
			hit = hit or str(e).contains(k)
		if not hit:
			miss.append(k)
	check.call(miss.is_empty(), "validator_catches_bad_content", "missing=%s" % str(miss))

	# ---------- 2. 进山：守山弟子在山门，执法弟子在太极广场，掌教在大殿（松鹤在丹房，由 --verify-wudang-alchemy 管），都站在可行走面上
	router.travel_to("S05_wudang_mountain", "from_mountain", true)
	for _i in range(6):
		await tree.process_frame
	var at_gate := false
	for e in dq.active_npc_entries:
		at_gate = at_gate or str(e["npc_id"]) == GATE
	var gp: Array = (dq.npcs_by_id[GATE] as Dictionary)["pos"]
	var gy := RegionWudangMountain.sample_walkable_height(Vector2(float(gp[0]), float(gp[2])))
	check.call(at_gate and absf(gy - float(gp[1])) < 0.08, "gatekeeper_stands_at_the_gate", "y=%.2f ground=%.2f" % [float(gp[1]), gy])
	var gate_clip := _npcs_clipping_colliders(main_node, dq, [GATE], "RegionS05GateCollisions")
	check.call(gate_clip.is_empty(), "gatekeeper_clear_of_colliders", str(gate_clip))
	main_node.player.set_pose(Vector3(float(gp[0]) - 0.9, gy, float(gp[2]) + 0.3), 3, 0)
	check.call(dq.try_interact_nearby(true) and dq.is_dialogue_open and dq.active_dialogue_npc_id == GATE, "gatekeeper_talks_when_approached", dq.active_dialogue_npc_id)
	dq.close_dialogue()
	router.travel_to(REGION, "from_mountain_gate", true)
	for _i in range(6):
		await tree.process_frame
	check.call(router.current_region_id == REGION, "entered_wudang")
	var spawned := []
	for e in dq.active_npc_entries:
		spawned.append(str(e["npc_id"]))
	check.call(spawned.has(GATE) and not spawned.has(MASTER) and spawned.has(ENFORCER) and not spawned.has(STEWARD), "wudang_npcs_spawned", str(spawned))
	var off := []
	for nid in [ENFORCER]:
		var p: Array = (dq.npcs_by_id[nid] as Dictionary)["pos"]
		var h := RegionWudangMountain.sample_walkable_height(Vector2(float(p[0]), float(p[2])))
		if absf(h - float(p[1])) > 0.08:
			off.append("%s y=%.2f ground=%.2f" % [nid, float(p[1]), h])
	check.call(off.is_empty(), "npcs_stand_on_walkable_ground", str(off))
	var clip := _npcs_clipping_colliders(main_node, dq, [ENFORCER])
	check.call(clip.is_empty(), "npcs_clear_of_s05_colliders", str(clip))

	_fresh_start(gs, sm, dir, ms)
	# 掌教在大殿里，走到跟前就能说话
	await _travel(main_node, router, HALL, "from_yard")
	var mp: Array = (dq.npcs_by_id[MASTER] as Dictionary)["pos"]
	var in_hall: bool = dq.active_npc_entries.any(func(e: Dictionary) -> bool: return str(e["npc_id"]) == MASTER)
	check.call(in_hall and absf(RegionWudangHall.sample_walkable_height(Vector2(float(mp[0]), float(mp[2]))) - float(mp[1])) < 0.08, "master_stands_in_the_hall", str(mp))
	var hall_clip := _npcs_clipping_colliders(main_node, dq, [MASTER], "RegionS05HallCollisions")
	check.call(hall_clip.is_empty(), "master_clear_of_hall_colliders", str(hall_clip))
	var hall := router.get_nearby_region_point(Vector3(0.0, 0.0, 1.0))
	check.call(hall.is_empty() or str(hall.get("id", "")) != "sect_hall", "sect_hall_anchor_hidden_near_master")
	var holders := [HALL, REGION].filter(func(r: String) -> bool: return (router.regions_by_id[r]["facility_anchors"] as Array).any(func(a: Dictionary) -> bool: return a["facility_id"] == "sect_hall"))
	check.call(holders == [HALL], "sect_hall_anchor_only_in_the_hall", str(holders))
	main_node.player.set_pose(Vector3(float(mp[0]) - 0.3, 0.0, float(mp[2]) + 1.0), 3, 0)
	check.call(dq.try_interact_nearby(true) and dq.active_dialogue_npc_id == MASTER, "master_talks_when_approached", dq.active_dialogue_npc_id)
	# 对话时两个人都在对话框上方，关掉后镜头回到原处。无头窗口的比例不同，先摆成 1280×720 再量
	var root := tree.root
	var old_size := root.size
	root.size = Vector2i(1280, 720)
	for _i in range(4):
		await tree.process_frame
	var plain: Dictionary = main_node.follow_pose_at(0, main_node.player.position)
	var talk: Dictionary = main_node.get_preset_pose(0)
	var top := dq.dialogue_panel.get_global_rect().position.y / dq.dialogue_panel.get_viewport_rect().size.y
	var low := 0.0
	var head := 1.0
	var low_plain := 0.0
	for f: Vector3 in [main_node.player.position, Vector3(float(mp[0]), float(mp[1]), float(mp[2]))]:
		low = maxf(low, _screen_y(talk, f))
		low_plain = maxf(low_plain, _screen_y(plain, f))
		head = minf(head, _screen_y(talk, f + Vector3(0.0, 1.9, 0.0)))
	check.call(absf(top - 453.0 / 720.0) < 0.01 and low_plain > top and low < top and head > 0.05, "talk_camera_keeps_both_above_the_panel", "head=%.2f feet=%.2f (不平移 %.2f) panel=%.2f" % [head, low, low_plain, top])
	root.size = old_size
	dq.close_dialogue()
	check.call((main_node.get_preset_pose(0)["pos"] as Vector3).is_equal_approx(plain["pos"]), "talk_camera_returns")
	await _travel(main_node, router, BACK, "from_moon_gate")
	var med := router.get_nearby_region_point(RegionWudangBack.AT + Vector3(22.4, 0.34, -0.4))
	check.call(str(med.get("id", "")) == "meditation_room" and str(med.get("prompt", "")).contains("静坐"), "meditation_prompt_rewritten", str(med))
	await _travel(main_node, router, REGION, "from_mountain_gate")

	# ---------- 3. 拜师：没过上山暗考时沈青鸢不在广场，守山弟子指路；过了只差试剑
	for _i in range(3):
		await tree.process_frame
	check.call(not dq.is_npc_spawned(SENIOR), "senior_not_in_plaza_before_hidden_trial")
	dq.open_dialogue_for_npc(GATE)
	check.call(dq.active_dialogue_id.begins_with("rt_sect_") and _all_pages(dq).contains("从牌坊往上走"), "gatekeeper_points_up_the_mountain", _all_pages(dq))
	dq.close_dialogue()
	dir.handle_action("sect:trial_duel:" + SID)
	await tree.process_frame
	await tree.process_frame
	check.call(not main_node.in_battle_mode, "no_duel_before_hidden_trial")
	check.call(dir.pass_trial_steps(SID) and not dir.pass_trial_steps(SID), "hidden_trial_passes_once")
	for _i in range(3):
		await tree.process_frame
	check.call(dq.is_npc_spawned(SENIOR) and dir.provide_indicator(SENIOR) == "！", "senior_waits_in_plaza")
	var senior_clip := _npcs_clipping_colliders(main_node, dq, [SENIOR])
	check.call(senior_clip.is_empty(), "senior_clear_of_colliders", str(senior_clip))
	dq.open_dialogue_for_npc(SENIOR)
	_pick(dq, _find_choice(dq, "接她三招"))
	await tree.process_frame
	await tree.process_frame
	await _finish_battle(main_node, main_node.get("battle_manager"), true)
	check.call(bool(sm.get_state(SID)["trial_passed"]), "trial_ends_with_real_fight")
	dq.close_dialogue()

	# ---------- 4. 拜师：善恶不够被拒 → 够了入门
	gs.set_morality(4)
	check.call(dir.provide_indicator(MASTER) == "！", "master_shows_exclamation_after_trial")
	dq.open_dialogue_for_npc(MASTER)
	_pick(dq, _find_choice(dq, "拜师"))
	var refuse := _all_pages(dq)
	check.call(not sm.is_member(SID) and refuse.contains("善行") and dq.toast_lbl.text.contains("善恶 10 以上"), "join_refused_on_morality", refuse)
	dq.close_dialogue()
	gs.set_morality(12)
	dq.open_dialogue_for_npc(MASTER)
	_pick(dq, _find_choice(dq, "拜师"))
	dq.close_dialogue()
	check.call(sm.is_member(SID) and sm.get_rank(SID) == "outer", "joined_as_outer_disciple")
	sm.get_state(SID)["scene_seed"] = 0 # 情景从第一个轮起，下面好核对
	dir.get_story(SID)["daily_seen"]["wd_taiji_sparring"] = 2

	# ---------- 5. 执法弟子派差 + 设施日常
	dq.open_dialogue_for_npc(ENFORCER)
	var duty := _all_pages(dq)
	var today := sm.dispatch_dailies(SID)
	check.call(duty.contains("挑两件，办完就行") and today.size() == 3 and not today.has("wd_jingxiang_errand"), "enforcer_dispatches_outer_dailies", str(today))
	dq.close_dialogue()
	sm.get_state(SID)["dailies_today"] = ["wd_alchemy_watch", "wd_taiji_sparring"] # 固定两件，下面好核对（派差轮换由 --verify-wudang-play 管）
	await _travel(main_node, router, ALCHEMY, "from_yard")
	var alch := router.get_nearby_region_point(Vector3(0.0, 0.4, 0.35))
	check.call(str(alch.get("prompt", "")).contains("丹房看火"), "alchemy_prompt_shows_daily", str(alch.get("prompt", "")))
	await _travel(main_node, router, REGION, "from_mountain_gate")
	var sup0 := sm.get_renown(SID)
	var silver0 := gs.silver
	check.call(dir.interact_facility(ALCHEMY, "alchemy_room") and dq.is_dialogue_open, "alchemy_daily_opens_choice")
	check.call(dq.dlg_speaker_lbl.text == "丹房炼丹炉", "facility_dialogue_speaker_label", dq.dlg_speaker_lbl.text)
	_pick(dq, _find_choice(dq, "撤柴"))
	dq.close_dialogue()
	check.call(sm.get_renown(SID) == sup0 + 4 and gs.silver == silver0 + 20, "best_choice_completes_with_bonus", "renown %d->%d silver %d->%d" % [sup0, sm.get_renown(SID), silver0, gs.silver])
	dir.interact_facility(REGION, "taiji_courtyard")
	_pick(dq, _find_choice(dq, "让他一招"))
	dq.close_dialogue()
	var done: Array = sm.get_state(SID)["dailies_done"]
	check.call(not done.has("wd_taiji_sparring") and dir.resolve_daily_choice(SID, "wd_taiji_sparring", 1).get("reason", "") == "failed_today", "failed_daily_locked_for_the_day")
	var day0 := sm.current_day
	dir.rest_one_day(SID)
	check.call(sm.current_day == day0 + 1, "first_night_is_one_night")
	dir.rest_one_day(SID)
	check.call(sm.current_day == day0 + 30 and GameStateStore.day_of_month(gs.world_calendar) == 1 and gs.stamina == gs.max_stamina, "meditation_rest_advances_day_and_restores")

	# ---------- 6. 晋升内门 + 门规：打翻村民 → 受罚、思过、停丹房
	sm.grant_renown(SID, 40 - sm.get_renown(SID))
	dq.open_dialogue_for_npc(MASTER)
	dq.close_dialogue()
	check.call(sm.get_rank(SID) == "inner", "master_promotes_to_inner")
	var found_errand := false
	for _d in range(12):
		if sm.dispatch_dailies(SID).has("wd_jingxiang_errand"):
			found_errand = true
			break
		gs.advance_day(30)
	check.call(found_errand, "inner_rank_unlocks_errand_daily")
	var ren0 := sm.get_renown(SID)
	dq.open_dialogue_for_npc(ENFORCER)
	_pick(dq, _find_choice(dq, "行侠"))
	_pick(dq, _find_choice(dq, "打翻"))
	dq.close_dialogue()
	check.call(sm.get_renown(SID) == ren0 - 10 and sm.is_confined(SID) and sm.is_suspended(SID, "alchemy_room"), "deed_choice_triggers_rule_penalty", "renown %d->%d" % [ren0, sm.get_renown(SID)])
	dir.interact_facility(ALCHEMY, "alchemy_room")
	check.call(dq.toast_lbl.text.contains("思过") and not dq.is_dialogue_open, "facilities_blocked_while_confined", dq.toast_lbl.text)
	dq.open_dialogue_for_npc(STEWARD)
	check.call(_all_pages(dq).contains("不让你进丹房"), "steward_mentions_suspension")
	dq.close_dialogue()
	dir.rest_one_day(SID, true)
	check.call(not sm.is_confined(SID), "confinement_served_in_meditation_room")

	# ---------- 7. 存档往返（剧情开始前快照）
	var snap := gs.export_save_slot("verify_sect", ms).to_dict()
	check.call((snap.get("system_states", {}) as Dictionary).has("sect") and (snap["system_states"] as Dictionary).has("sect_story"), "save_slot_contains_sect_states")

	# ---------- 8. 剧情（昌盛线）：登册 → 次日开场选打法 → 两胜一负 → 查到线索 → 拿下真凶
	sm.grant_renown(SID, 60 - sm.get_renown(SID))
	sm.get_state(SID)["joined_day"] = sm.current_day - 180
	check.call(sm.can_trigger_arc(SID)["reason"] == "too_soon" and _lines_of(dq, ENFORCER).contains("入冬"), "arc_waits_for_the_season")
	_old_hand(sm)
	gs.set_flag("wudang_morning_sparring_habit", false)
	check.call(not dir.can_sign_up(SID), "arc_waits_for_the_pavilion_scene")
	gs.set_flag("wudang_morning_sparring_habit", true)
	check.call(dir.provide_indicator(ENFORCER) == "！", "enforcer_flags_arc_ready")
	dq.open_dialogue_for_npc(ENFORCER)
	_pick(dq, _find_choice(dq, "大典"))
	_pick(dq, _find_choice(dq, "登册"))
	dq.close_dialogue()
	var st := dir.get_story(SID)
	check.call(int(st["arc_stage"]) == SectStoryDirector.ARC_PREP and not dir.check_cond(SID + ":arc_day"), "signing_up_waits_for_tomorrow")
	gs.advance_day(1)
	check.call(dir.check_cond(SID + ":arc_day") and not bool(dir.open_arena(SID, "bogus")["ok"]) and bool(dir.open_arena(SID, "attack")["ok"]), "arena_opens_next_day")
	for _i in range(3):
		await tree.process_frame
	check.call(dq.npc_region(ENFORCER) == "S05_wudang_dorm" and dq.npc_region(MASTER) == REGION and not dq.is_npc_spawned(ENFORCER) and dq.is_npc_spawned(MASTER), "cast_moves_for_the_ceremony")
	var moved := []
	for nid in [MASTER, SENIOR, ENFORCER]:
		var mpos: Array = (dq.npcs_by_id[nid] as Dictionary)["pos"]
		var mxz := Vector2(float(mpos[0]), float(mpos[2]))
		var my := RegionWudangDorm.sample_walkable_height(mxz) if nid == ENFORCER else RegionWudangMountain.sample_walkable_height(mxz)
		if absf(my - float(mpos[1])) > 0.08:
			moved.append("%s y=%.2f ground=%.2f" % [nid, float(mpos[1]), my])
	moved.append_array(_npcs_clipping_colliders(main_node, dq, [MASTER, SENIOR]))
	check.call(moved.is_empty(), "ceremony_spots_are_clear", str(moved))
	dir.interact_facility(ALCHEMY, "alchemy_room")
	check.call(dq.toast_lbl.text.contains("差事都停了"), "chores_pause_during_ceremony", dq.toast_lbl.text)
	check.call(dir.provide_indicator(STEWARD) == "？", "steward_flags_investigation")
	dq.open_dialogue_for_npc(STEWARD)
	_pick(dq, _find_choice(dq, "投毒"))
	for clue in ["水口", "黑渣", "来人"]:
		_advance_to_choices(dq)
		_pick(dq, _find_choice(dq, clue))
	dq.close_dialogue()
	check.call(dir.check_cond(SID + ":clues>=3") and dir.provide_indicator(STEWARD) != "？", "three_clues_from_steward", str(st["clues"]))
	check.call(str(router.get_nearby_region_point(Vector3(0.0, 0.05, 3.0)).get("prompt", "")).contains("擂台"), "taiji_prompt_shows_arena")
	var ren_a := sm.get_renown(SID)
	var bt1 := await _fight_bout_via_ui(main_node, dir, dq, true)
	check.call(bool(bt1["entered"]) and str(bt1["encounter"]) == "wudang_arena_tiebi" and str(bt1["foes"]) == "铁臂散修" and int(bt1["hp"]) == 620, "arena_bout_enters_real_battle", str(bt1))
	check.call(sm.get_renown(SID) == ren_a + 2, "attack_stance_earns_renown_per_win", "%d -> %d" % [ren_a, sm.get_renown(SID)])
	check.call(str(bt1["sprite"]) == "wudang_ironarm" and str(bt1["intro_portrait"]) == "portrait_dlg_wudang_ironarm.png", "arena_foe_uses_official_sprite_and_portrait", str(bt1))
	check.call(int(st["arena_wins"]) == 1 and str(bt1["after"]).contains("胜了这一场"), "bout1_won_via_battle", str(bt1["after"]))
	var arena_day := sm.current_day
	check.call(dir.can_fight_today(SID) and dir.day_hint(REGION).contains("擂台"), "next_bout_same_morning", dir.day_hint(REGION))
	var bt2 := await _fight_bout_via_ui(main_node, dir, dq, true)
	check.call(str(bt2["foes"]) == "双刀散修" and int(st["arena_wins"]) == 2, "bout2_vs_twin_blades_won", str(bt2))
	var mp0 := gs.martial_points
	var bt3 := await _fight_bout_via_ui(main_node, dir, dq, false)
	check.call(str(bt3["foes"]) == "黑袍首领" and not main_node.in_battle_mode, "bout3_retreat_returns_to_world", str(bt3))
	check.call(int(st["arena_wins"]) == 2 and int(st["arc_stage"]) == SectStoryDirector.ARC_VERDICT, "three_bouts_two_wins")
	check.call(sm.current_day == arena_day, "three_bouts_in_one_morning")
	check.call(not bool(dir.resolve_verdict(SID, "bogus")["ok"]) and bool(dir.resolve_verdict(SID, "catch")["ok"]) and int(st["arc_stage"]) == SectStoryDirector.ARC_DONE and gs.inventory_items.has("半枚青玉牌"), "verdict_settles_the_ceremony")
	check.call(not bool(dir.resolve_verdict(SID, "catch")["ok"]), "verdict_only_once")
	for _i in range(3):
		await tree.process_frame
	check.call(dq.npc_region(ENFORCER) == REGION and dq.npc_region(MASTER) == HALL, "cast_goes_home_after_ceremony")
	check.call(sm.get_fortune(SID) == SectManager.FORTUNE_PROSPER and sm.get_renown_cap(SID) == 100 and bool(gs.get_flag("wudang_alchemy_recipe_free", false)), "prosper_ending_unlocks_100_cap")
	check.call(gs.martial_points >= mp0 + 100 and gs.inventory_items.has("上品纯阳丹方"), "prosper_rewards_granted")

	# ---------- 9. 昌盛福利：丹方（停丹房期间不给，期满才给）
	dq.open_dialogue_for_npc(STEWARD)
	check.call(sm.is_suspended(SID, "alchemy_room") and _find_choice(dq, "纯阳丹") < 0, "no_gift_while_alchemy_suspended")
	dq.close_dialogue()
	gs.advance_day(60)
	dq.open_dialogue_for_npc(STEWARD)
	var gift := _find_choice(dq, "纯阳丹")
	check.call(gift >= 0, "steward_offers_prosper_gift")
	_pick(dq, gift)
	dq.close_dialogue()
	dq.open_dialogue_for_npc(STEWARD)
	check.call(gs.inventory_items.has("上品纯阳丹") and _find_choice(dq, "纯阳丹") < 0, "gift_once_per_month")
	dq.close_dialogue()

	# ---------- 10. 出师大考：失败冷却 → 重考通过
	dq.open_dialogue_for_npc(MASTER)
	check.call(sm.get_rank(SID) == "true_disciple", "promoted_to_true_disciple")
	ms.learned_internal_ranks["art_wudang_chunyang"] = 3
	check.call(sm.check_graduation(SID)["reason"] == "art_too_low" and str(dir.graduation_block_pages(SID)).contains("四重"), "graduation_needs_the_heart_art")
	ms.learned_internal_ranks["art_wudang_chunyang"] = 4
	_pick(dq, _find_choice(dq, "出师"))
	for worst in [1, 0, 2]:
		_pick(dq, worst)
	check.call(_current_text(dq).contains("下个月再来") and sm.is_member(SID), "graduation_fail_cooldown")
	dq.close_dialogue()
	gs.advance_day(30)
	dq.open_dialogue_for_npc(MASTER)
	_pick(dq, _find_choice(dq, "出师"))
	for best in [0, 1, 0]:
		_pick(dq, best)
	_pick(dq, _find_choice(dq, "赐招"))
	await tree.process_frame
	await tree.process_frame
	await _finish_battle(main_node, main_node.get("battle_manager"), true)
	dq.close_dialogue()
	check.call(sm.get_state(SID)["status"] == SectManager.STATUS_GRADUATED and gs.inventory_items.has("武当出师文牒"), "graduation_exam_passed")
	dq.open_dialogue_for_npc(STEWARD)
	var stw_txt := _all_pages(dq)
	dq.close_dialogue()
	dq.open_dialogue_for_npc(ENFORCER)
	var enf_txt := _all_pages(dq)
	dq.close_dialogue()
	check.call(stw_txt.contains("师弟回来啦") and not stw_txt.contains("施主") and enf_txt.contains("出师了"), "graduate_treated_as_alumnus_not_outsider", stw_txt + enf_txt)

	# ---------- 11. 读档：回到剧情开始前（在籍内门、剧情未开）
	var ok_load := gs.import_save_slot(SaveSlotData.from_dict(snap), ms)
	var st2 := dir.get_story(SID)
	check.call(ok_load and sm.is_member(SID) and sm.get_rank(SID) == "inner" and int(st2["arc_stage"]) == SectStoryDirector.ARC_NONE, "load_restores_sect_and_story")
	var old_snap := snap.duplicate(true)
	old_snap.erase("system_states")
	gs.import_save_slot(SaveSlotData.from_dict(old_snap), ms)
	check.call(not sm.is_member(SID) and int(dir.get_story(SID)["arc_stage"]) == 0, "old_save_without_sect_resets_sect")
	var day_synced := sm.current_day == SectManager.calendar_to_day(gs.world_calendar)
	var day_before_adv := sm.current_day
	gs.advance_day(1)
	check.call(day_synced and sm.current_day == day_before_adv + 1, "old_save_resyncs_sect_day_to_calendar", "sm=%d cal=%d" % [sm.current_day, SectManager.calendar_to_day(gs.world_calendar)])
	dir.import_state({"schema_version": 1, "story": {SID: {"arc_stage": 2, "clues": ["spring"]}}})
	var null_story := {"schema_version": 1, "story": {SID: {"arc_stage": null, "clues": {}, "arena_bout": [], "arena_wins": "x", "arc_day": {}, "poisoner_caught": null, "daily_failed": {"alchemy": null}}}}
	var null_ok := dir.import_state(null_story)
	var ns := dir.get_story(SID)
	var null_sm := sm.import_state({"schema_version": null, "states": {}})
	var null_sm2 := sm.import_state({"schema_version": 1, "current_day": null, "states": {SID: {"loyalty": null, "support": [], "offense_counts": {"no_harm_villagers": {}}, "suspensions": {"alchemy_room": null}, "hunted": "yes"}}})
	check.call(SectManager.to_int("1e400", 7) == 7 and SectManager.to_int(1e300, 7) == 7 and SectManager.to_bool(NAN, false) == false and SectManager.to_bool(INF, false) == false and SectManager.to_float("1e400", 2.0) == 2.0, "converters_reject_nan_inf_and_overflow")
	check.call(null_ok and int(ns["arc_stage"]) == 0 and (ns["clues"] as Array).is_empty() and int(ns["arena_bout"]) == 0 and not null_sm and null_sm2 and sm.get_renown(SID) == 0, "null_and_container_fields_sanitized_without_errors", str(ns))
	# 改版前查案或打擂打到一半的旧档：回到登册之后，从开场重新接上
	for old_stage in [1, 2]:
		dir.import_state({"schema_version": 1, "story": {SID: {"arc_stage": old_stage, "arc_stance": "fight", "clues": ["spring"], "poisoner_caught": true, "arena_bout": 2, "arena_wins": 2}}})
		var os := dir.get_story(SID)
		check.call(int(os["arc_stage"]) == SectStoryDirector.ARC_PREP and int(os["arena_bout"]) == 0 and not bool(os["poisoner_caught"]) and str(os["arc_stance"]) == "", "old_midarc_save_restarts_ceremony_%d" % old_stage)
	var keep := dir.export_state()
	dir.import_state(JSON.parse_string(JSON.stringify(keep)))
	check.call(int(dir.get_story(SID)["arc_stage"]) == SectStoryDirector.ARC_PREP and int(dir.get_story(SID)["arc_rev"]) == SectStoryDirector.ARC_REV, "new_save_is_not_reset")
	var dirty := {"schema_version": 1, "story": {SID: {"arc_stage": 9, "clues": ["spring", "bogus", "spring"], "arena_bout": 7, "arena_wins": 9}, "nope": {}}}
	dir.import_state(dirty)
	var ds := dir.get_story(SID)
	check.call(int(ds["arc_stage"]) == SectStoryDirector.ARC_VERDICT and (ds["clues"] as Array) == ["spring"] and int(ds["arena_bout"]) == 3 and int(ds["arena_wins"]) == 3 and not dir.story.has("nope"), "dirty_story_save_sanitized")

	# ---------- 12. 剧情（衰落线）：借力打力 → 一胜两负 → 收了黑钱放人
	_fresh_start(gs, sm, dir, ms)
	_quick_join_inner(sm, gs)
	sm.grant_renown(SID, 60 - sm.get_renown(SID))
	dir.start_arc(SID)
	gs.advance_day(1)
	dir.open_arena(SID, "yield")
	var yb := await _fight_bout_via_ui(main_node, dir, dq, true)
	check.call(int(yb["hp"]) == 496 and str(yb["intro"]).contains("以柔克刚"), "yield_stance_weakens_arena_foe", str(yb))
	await _fight_bout_via_ui(main_node, dir, dq, false)
	check.call(int(dir.get_story(SID)["arena_bout"]) == 2 and int(dir.get_story(SID)["arena_wins"]) == 1 and dir.can_fight_today(SID), "arena_retreat_counts_as_loss", str(dir.get_story(SID)))
	dir.record_bout(SID, false)
	var ren_b := sm.get_renown(SID)
	var silver_b := gs.silver
	var reso := dir.resolve_verdict(SID, "bribe")
	check.call(sm.get_renown(SID) < ren_b and gs.silver == silver_b + 300 and sm.get_state(SID)["offense_counts"].get("no_assassin_contract", 0) == 1, "taking_bribe_breaks_rule", "renown=%d" % sm.get_renown(SID))
	check.call(bool(reso.get("ok", false)) and sm.get_fortune(SID) == SectManager.FORTUNE_DECLINE and sm.get_renown_cap(SID) == 60 and bool(gs.get_flag("xiangyang_bandit_rate_up", false)), "decline_ending_even_after_renown_drop", str(reso))

	# ---------- 13. 叛师 → 追杀 → 自废心法赎罪（#24）
	dq.open_dialogue_for_npc(MASTER)
	_advance_to_choices(dq)
	check.call(_find_choice(dq, "叛") < 0 and _find_choice(dq, "出师") >= 0, "no_betrayal_choice_at_the_master")
	dq.close_dialogue()
	sm.betray(SID, "renounce") # 旧存档和犯死律还会走到这一步
	check.call(sm.get_state(SID)["status"] == SectManager.STATUS_BETRAYED and bool(sm.get_state(SID)["hunted"]), "traitor_is_still_hunted")
	dq.open_dialogue_for_npc(GATE)
	check.call(_all_pages(dq).contains("你还敢回来"), "gatekeeper_recognises_traitor")
	dq.close_dialogue()
	var wrong_vein := sm.atone(SID, "forfeit_art", "art_tuna_basic")
	check.call(str(wrong_vein.get("reason", "")) == "art_not_sect_vein", "forfeit_must_be_sect_vein_art", str(wrong_vein))
	var prim0 := ms.primary_internal_id
	dq.open_dialogue_for_npc(ENFORCER)
	var forfeit_idx := _find_choice(dq, "自废")
	check.call(forfeit_idx >= 0 and _find_choice(dq, "赎罪银") >= 0, "enforcer_offers_atonement_choices")
	_pick(dq, forfeit_idx)
	dq.close_dialogue()
	check.call(not bool(sm.get_state(SID)["hunted"]) and ms.get_internal_rank("art_wudang_chunyang") == 0, "forfeit_removes_art")
	check.call(prim0 != "art_wudang_chunyang" or (ms.primary_internal_id != "art_wudang_chunyang" and ms.get_internal_rank(ms.primary_internal_id) > 0), "primary_reassigned_after_forfeit", ms.primary_internal_id)
	check.call(ms.check_meridian_conservation(), "meridian_points_conserved_after_forfeit")
	check.call(str(ms.forget_internal_art("art_not_exist").get("reason", "")) == "not_learned", "forget_unknown_art_rejected")
	var stale := []
	for pr in ms.presets:
		if pr != null and (pr.primary_internal_id == "art_wudang_chunyang" or pr.sub_internal_ids.has("art_wudang_chunyang")):
			stale.append(pr.slot_index)
	check.call(stale.is_empty(), "forfeit_scrubs_art_from_presets", str(stale))

	# 13b. 赎罪银：钱不够给中文理由；钱够时不会顺手废掉心法
	_fresh_start(gs, sm, dir, ms)
	_quick_join_inner(sm, gs)
	sm.betray(SID, "renounce")
	gs.silver = 10
	var poor := dir.atone(SID, "pay_silver")
	check.call(not bool(poor["ok"]) and str(poor["line"]).contains("银两不够") and not str(poor["line"]).contains("_"), "atone_fail_reason_localized", str(poor["line"]))
	gs.silver = 5000
	var cr0 := ms.get_internal_rank("art_wudang_chunyang")
	var paid := sm.atone(SID, "pay_silver", "art_wudang_chunyang")
	check.call(bool(paid.get("ok", false)) and ms.get_internal_rank("art_wudang_chunyang") == cr0 and cr0 > 0, "silver_atonement_never_forfeits_art", str(paid))
	dq.redirect_dialogue("dlg_wudang_qingxu_fallback")
	check.call(dq._pending_redirect_dialogue == "", "redirect_ignored_when_dialogue_closed")

	# ---------- 15. 叛门追杀遭遇战（#27）：野外伏击 → 应战 / 关对话也开打 → 胜负结算 → 两胜后不再追；伏击时可赎罪
	var bm: BattleManager = main_node.get("battle_manager")
	_fresh_start(gs, sm, dir, ms)
	_quick_join_inner(sm, gs)
	sm.betray(SID, "renounce")
	dir.hunt_roll_override = 0.0
	await _travel(main_node, router, "C01_luoyang_city", "from_east_road")
	check.call(not dq.is_dialogue_open, "no_hunt_ambush_in_safe_city")
	await _travel(main_node, router, "T02_heifeng_road_proto", "from_east")
	var amb := _all_pages(dq)
	check.call(dq.active_portrait_file == "portrait_dlg_wudang_enforcer.png", "hunt_ambush_shows_enforcer_portrait", dq.active_portrait_file)
	check.call(dq.is_dialogue_open and amb.contains("可算找着你了") and _find_choice(dq, "拔剑") >= 0 and _find_choice(dq, "赎罪银") >= 0 and _find_choice(dq, "逃走") < 0, "hunt_ambush_in_wild_region", amb)
	var actors := dir._ambush_actors
	var hero_x := (main_node.get("player") as PlayerController).position.x
	var blocking := actors != null and actors.get_child_count() == 2 and actors.is_visible_in_tree()
	if blocking:
		for a in actors.get_children():
			blocking = blocking and (a as Node3D).global_position.x < hero_x - 1.0 # 从东口进来往西走，人在西边
	check.call(blocking, "ambush_actors_block_the_road")
	_pick(dq, _find_choice(dq, "拔剑"))
	await tree.process_frame
	await tree.process_frame
	var hunt_names: Array[String] = []
	for d in bm.dummies:
		hunt_names.append(d.unit_name)
	check.call(main_node.in_battle_mode and bm.current_encounter == "wudang_hunt_squad" and hunt_names == ["武当执法师兄", "武当执法师弟"], "hunt_ambush_enters_battle", str(hunt_names))
	check.call(bm.dummies[0].get_short_name() != bm.dummies[1].get_short_name(), "hunt_squad_short_names_differ", "%s / %s" % [bm.dummies[0].get_short_name(), bm.dummies[1].get_short_name()])
	check.call(actors.get_child_count() == 2 and not actors.is_visible_in_tree(), "ambush_actors_hidden_in_battle")
	check.call(bm.dummies.all(func(d: BattleUnit) -> bool: return d.sprite_variant == "wudang_enforcer"), "hunt_squad_uses_enforcer_sprite")
	# 审查 M1：剧情遭遇里 N 不能换成木桩、R / 按钮不能重开
	bm.cycle_encounter()
	check.call(bm.current_encounter == "wudang_hunt_squad", "story_battle_cannot_cycle_to_training", bm.current_encounter)
	bm.hero.hp = 100
	bm.request_restart()
	var hidden_restart := bm.hud._restart_buttons.all(func(b: Control) -> bool: return not b.visible)
	check.call(bm.hero.hp == 100 and bm.encounter_locked and hidden_restart and bm.hud._restart_buttons.size() == 2, "story_battle_cannot_restart", "hp=%d" % bm.hero.hp)
	await _finish_battle(main_node, bm, true)
	check.call(_all_pages(dq).contains("看你往哪儿跑") and int(dir.get_story(SID)["hunt_wins"]) == 1 and bool(sm.get_state(SID)["hunted"]), "hunt_first_win_repels_but_hunt_continues")
	var seen_after := actors.is_visible_in_tree() and actors.get_child_count() == 2
	dq.close_dialogue()
	check.call(seen_after and actors.get_child_count() == 0, "ambush_actors_leave_after_last_words")
	await _travel(main_node, router, "C01_luoyang_city", "from_east_road")
	await _travel(main_node, router, "T02_heifeng_road_proto", "from_east")
	check.call(not dq.is_dialogue_open and not main_node.in_battle_mode, "hunt_at_most_once_per_day")
	gs.advance_day(1)
	gs.silver = 500
	await _travel(main_node, router, "C01_luoyang_city", "from_east_road")
	await _travel(main_node, router, "T02_heifeng_road_proto", "from_east")
	dq.close_dialogue()
	await tree.process_frame
	await tree.process_frame
	check.call(main_node.in_battle_mode and bm.current_encounter == "wudang_hunt_squad", "closing_ambush_dialogue_still_fights")
	await _finish_battle(main_node, bm, false)
	check.call(gs.silver == 400 and bool(sm.get_state(SID)["hunted"]) and _all_pages(dq).contains("罚没了 100 两"), "hunt_loss_fines_silver", "silver=%d" % gs.silver)
	dq.close_dialogue()
	gs.advance_day(1)
	dir.hunt_roll_override = 0.99
	await _travel(main_node, router, "C01_luoyang_city", "from_east_road")
	await _travel(main_node, router, "T02_heifeng_road_proto", "from_east")
	check.call(not dq.is_dialogue_open, "hunt_roll_can_miss")
	dir.hunt_roll_override = 0.0
	gs.advance_day(1)
	await _travel(main_node, router, "C01_luoyang_city", "from_east_road")
	await _travel(main_node, router, "T02_heifeng_road_proto", "from_east")
	_pick(dq, _find_choice(dq, "拔剑"))
	await tree.process_frame
	await tree.process_frame
	await _finish_battle(main_node, bm, true)
	check.call(_all_pages(dq).contains("不追了") and not bool(sm.get_state(SID)["hunted"]) and not bool(gs.get_flag("sect_wudang_hunting", true)) and sm.get_state(SID)["status"] == SectManager.STATUS_BETRAYED, "hunt_called_off_after_two_wins")
	dq.close_dialogue()
	var hsave := dir.export_state()
	dir.reset_story()
	dir.import_state(hsave)
	check.call(int(dir.get_story(SID)["hunt_wins"]) == 2 and int(dir.get_story(SID)["hunt_last_day"]) == sm.current_day, "hunt_progress_saved")
	check.call(not bm.encounter_locked, "story_lock_released_after_battle")
	# 审查 M4：追杀战打到一半读入别的存档，旧战果不能写进新档
	dir._pending_hunt = {"sid": SID, "encounter": "wudang_hunt_squad"}
	dir._hunt_ambush_sid = SID
	dir.import_state(hsave)
	var silver_before := gs.silver
	dir.on_encounter_finished("wudang_hunt_squad", false)
	await tree.process_frame
	check.call(dir._pending_hunt.is_empty() and dir._hunt_ambush_sid == "" and gs.silver == silver_before and not dq.is_dialogue_open, "import_drops_pending_story_battles")
	var not_hunted := dir.record_hunt_result(SID, false)
	check.call(not bool(not_hunted["ok"]) and gs.silver == silver_before, "hunt_result_ignored_when_not_hunted")
	_fresh_start(gs, sm, dir, ms)
	_quick_join_inner(sm, gs)
	sm.betray(SID, "renounce")
	gs.silver = 5000
	gs.advance_day(1)
	await _travel(main_node, router, "C01_luoyang_city", "from_east_road")
	await _travel(main_node, router, "T02_heifeng_road_proto", "from_east")
	_pick(dq, _find_choice(dq, "赎罪银"))
	dq.close_dialogue()
	await tree.process_frame
	await tree.process_frame
	check.call(not main_node.in_battle_mode and not bool(sm.get_state(SID)["hunted"]) and gs.silver == 2000, "ambush_atonement_avoids_battle", "silver=%d" % gs.silver)
	check.call(actors.get_child_count() == 0, "ambush_actors_leave_after_atonement")
	actors.block_road("wudang_hunt_squad", Vector3(-14.2, 0.65, 1.5), 2)
	check.call(actors.get_children().all(func(a: Node3D) -> bool: return a.position.x > -13.2), "ambush_actors_from_west_stand_east")
	actors.clear()
	# 审查 M5：真实切图（墨幕）时，等墨幕散了再弹伏击，对话开着期间人不能动
	_fresh_start(gs, sm, dir, ms)
	_quick_join_inner(sm, gs)
	sm.betray(SID, "renounce")
	gs.advance_day(1)
	await _travel(main_node, router, "C01_luoyang_city", "from_east_road")
	router.travel_to("T02_heifeng_road_proto", "from_east", false)
	var mid_open := false
	for _i in range(240):
		await tree.process_frame
		if router.is_transition_busy() and dq.is_dialogue_open:
			mid_open = true
		if not router.is_transition_busy() and dq.is_dialogue_open:
			break
	var player: PlayerController = main_node.get("player")
	check.call(not mid_open and dq.is_dialogue_open and player.controls_locked and router.current_region_id == "T02_heifeng_road_proto", "curtain_travel_ambush_waits_and_stays_locked", "mid_open=%s locked=%s" % [mid_open, player.controls_locked])
	dq.close_dialogue()
	await tree.process_frame
	await tree.process_frame
	if main_node.in_battle_mode:
		main_node.call("_exit_battle_immediate")
	# PR #28 审查 S1：伏击对话开着时被带进安全区，不能在城里开打
	_fresh_start(gs, sm, dir, ms)
	_quick_join_inner(sm, gs)
	sm.betray(SID, "renounce")
	gs.advance_day(1)
	await _travel(main_node, router, "C01_luoyang_city", "from_east_road")
	await _travel(main_node, router, "T02_heifeng_road_proto", "from_east")
	var ambush_open := dq.is_dialogue_open and actors.get_child_count() == 2
	await _travel(main_node, router, "C01_luoyang_city", "from_east_road")
	await tree.process_frame
	await tree.process_frame
	check.call(ambush_open and not main_node.in_battle_mode and actors.get_child_count() == 0, "ambush_cancelled_when_leaving_for_safe_zone")
	dir.hunt_roll_override = -1.0

	# ---------- 14. 运行时对话全部过 45 字校验
	var rt_errs: Array[String] = []
	for did in dq.runtime_dialogue_ids.keys():
		if dq.dialogues_by_id.has(did):
			rt_errs.append_array(dq.validate_dialogue_dict(str(did), dq.dialogues_by_id[did]))
	check.call(rt_errs.is_empty() and dir._rt_counter > 20, "runtime_dialogues_within_45_chars", "generated=%d errs=%s" % [dir._rt_counter, str(rt_errs)])

	_fresh_start(gs, sm, dir, ms)
	var total := int(stats["passed"]) + failures.size()
	if failures.is_empty():
		print("[WDSECT_VERIFY_PASS] All %d wudang sect content checks passed!" % total)
		tree.quit(0)
	else:
		print("[WDSECT_VERIFY_FAIL] %d/%d failed: %s" % [failures.size(), total, str(failures)])
		tree.quit(1)


# ------------------------------------------------------------------ 实机截图（--capture-wudang-sect=<png>,<trial|daily|arena|hunt|hunt_battle>）

static func setup_capture(main_node: Node3D, scene: String) -> void:
	var dir: SectStoryDirector = main_node.get("sect_story_director")
	var sm: SectManager = main_node.get("sect_manager")
	var dq: DialogueQuestManager = main_node.get("dialogue_quest_manager")
	var router: WorldRouter = main_node.get("world_router")
	var gs: GameStateStore = main_node.get("game_state")
	var player: PlayerController = main_node.get("player")
	router.travel_to(REGION, "from_mountain_gate", true)
	_fresh_start(gs, sm, dir, main_node.get("martial_meridian_system"))
	var cam_pos := Vector3.ZERO
	var cam_tgt := Vector3.ZERO
	match scene:
		"daily":
			_quick_join_inner(sm, gs)
			await _travel(main_node, router, ALCHEMY, "from_yard")
			player.set_pose(Vector3(-0.6, 0.4, 0.4), 3, 0)
			sm.dispatch_dailies(SID)
			var today: Array = sm.get_state(SID)["dailies_today"]
			if not today.has("wd_alchemy_watch"):
				(sm.get_state(SID)["dailies_today"] as Array)[0] = "wd_alchemy_watch"
			dir.interact_facility(ALCHEMY, "alchemy_room")
			cam_pos = Vector3(0.4, 4.6, 12.0)
			cam_tgt = Vector3(0.4, 2.0, -1.0)
		"hunt", "hunt_battle":
			_quick_join_inner(sm, gs)
			sm.betray(SID, "renounce")
			dir.hunt_roll_override = 0.0 if scene == "hunt" else 1.0
			router.travel_to("T02_heifeng_road_proto", "from_east", true)
			if scene == "hunt_battle":
				dir.start_hunt_battle(SID)
			if dq.toast_panel != null:
				dq.toast_panel.visible = false
			return
		"arena", "arena_battle":
			_quick_join_inner(sm, gs)
			sm.grant_renown(SID, 60 - sm.get_renown(SID))
			dir.start_arc(SID)
			dir.open_arena(SID, "attack")
			player.set_pose(Vector3(0.35, 0.05, 4.1), 3, 0)
			dir.interact_facility(REGION, "taiji_courtyard")
			_advance_to_choices(dq)
			if scene == "arena_battle":
				dq.close_dialogue()
				dir.start_arena_battle(SID)
				return
			cam_pos = Vector3(0.9, 2.6, 10.6)
			cam_tgt = Vector3(-0.6, 0.6, 1.6)
		_:
			dir.pass_trial_steps(SID)
			await _travel(main_node, router, REGION, "from_mountain_gate")
			player.set_pose(Vector3(-2.3, 0.04, 1.3), 1, 0)
			dq.open_dialogue_for_npc(SENIOR)
			_advance_to_choices(dq)
			cam_pos = Vector3(-2.6, 2.6, 8.4)
			cam_tgt = Vector3(-2.8, 0.6, 0.9)
	if dq.toast_panel != null:
		dq.toast_panel.visible = false
	main_node.set("cam_cur_pos", cam_pos)
	main_node.set("cam_cur_target", cam_tgt)
	main_node.set("cam_cur_fov", 28.0)
	main_node.call("_apply_camera_immediate")
	var cam: Camera3D = main_node.get("camera")
	var attrs := cam.attributes as CameraAttributesPractical
	if attrs != null:
		attrs.dof_blur_near_distance = 2.5
		attrs.dof_blur_far_distance = 24.0
		attrs.dof_blur_amount = 0.05


# ------------------------------------------------------------------ helpers

## NPC 站位（按 0.3 米身宽）不许落进 S05 的任何盒形碰撞体里
static func _npcs_clipping_colliders(main_node: Node, dq: DialogueQuestManager, ids: Array, body: String = "RegionS05Collisions") -> Array:
	var out := []
	var col_root := main_node.find_child(body, true, false)
	if col_root == null:
		return ["no " + body]
	for nid in ids:
		var p: Array = (dq.npcs_by_id[nid] as Dictionary)["pos"]
		var wp := Vector3(float(p[0]), float(p[1]) + 0.6, float(p[2]))
		for cs in col_root.get_children():
			if not (cs is CollisionShape3D):
				continue
			var cyl := (cs as CollisionShape3D).shape as CylinderShape3D
			if cyl != null:
				var cp: Vector3 = (cs as CollisionShape3D).global_position
				if Vector2(cp.x - wp.x, cp.z - wp.z).length() < cyl.radius + 0.3 and absf(cp.y - wp.y) < cyl.height * 0.5 + 0.6:
					out.append("%s in %s" % [nid, cs.name])
				continue
			if not ((cs as CollisionShape3D).shape is BoxShape3D):
				continue
			var half: Vector3 = ((cs as CollisionShape3D).shape as BoxShape3D).size * 0.5
			var lp: Vector3 = (cs as CollisionShape3D).global_transform.affine_inverse() * wp
			if absf(lp.x) < half.x + 0.3 and absf(lp.z) < half.z + 0.3 and absf(lp.y) < half.y + 0.6:
				out.append("%s in %s" % [nid, cs.name])
	return out


## 世界坐标在这个机位下的屏幕高度，0 顶、1 底
static func _screen_y(pose: Dictionary, p: Vector3) -> float:
	var xf := Transform3D(Basis.IDENTITY, pose["pos"]).looking_at(pose["target"], Vector3.UP)
	var v := xf.affine_inverse() * p
	return 0.5 - 0.5 * v.y / (-v.z * tan(deg_to_rad(float(pose["fov"]) * 0.5)))


static func _travel(main_node: Node, router: WorldRouter, region: String, spawn: String) -> void:
	router.travel_to(region, spawn, true)
	for _i in range(3):
		await main_node.get_tree().process_frame


static func _finish_battle(main_node: Node, bm: BattleManager, win: bool) -> void:
	if win:
		for d in bm.dummies:
			d.apply_damage(99999, true, bm.hero.position)
		bm._check_battle_end()
	main_node.call("_exit_battle_immediate")
	await main_node.get_tree().process_frame
	await main_node.get_tree().process_frame


static func _fresh_start(gs: GameStateStore, sm: SectManager, dir: SectStoryDirector, ms: MartialMeridianSystem) -> void:
	sm.reset_states()
	dir.reset_story()
	for f in ["wudang_fake_manual", "wudang_hidden_trial_steps", "cs_seen_wd_fake_manual", "cs_seen_wd_reveal_fail"]:
		gs.set_flag(f, false)
	gs.set_flag("wudang_morning_sparring_habit", true)
	gs.set_morality(0)
	gs.stamina = gs.max_stamina
	if ms != null:
		ms.reset_to_showcase_state(false)


static func _quick_join_inner(sm: SectManager, gs: GameStateStore) -> void:
	gs.set_morality(15)
	sm.pass_trial(SID)
	sm.join_sect(SID)
	sm.grant_renown(SID, 40)
	sm.try_promote(SID)
	_old_hand(sm)


## 入门早就满一年、纯阳功也有四重：大典不用等，办完就能出师
static func _old_hand(sm: SectManager) -> void:
	(sm.martial_sink as MartialMeridianSystem).learned_internal_ranks["art_wudang_chunyang"] = 4
	sm.get_state(SID)["joined_day"] = sm.current_day - 360


static func _lines_of(dq: DialogueQuestManager, npc: String) -> String:
	dq.open_dialogue_for_npc(npc)
	var t := _all_pages(dq)
	dq.close_dialogue()
	return t


static func _current_node(dq: DialogueQuestManager) -> Dictionary:
	var d: Dictionary = dq.dialogues_by_id.get(dq.active_dialogue_id, {})
	return (d.get("nodes", {}) as Dictionary).get(dq.active_dialogue_node_id, {})


static func _current_text(dq: DialogueQuestManager) -> String:
	return str(_current_node(dq).get("text", "")) if dq.is_dialogue_open else ""


static func _all_pages(dq: DialogueQuestManager) -> String:
	var d: Dictionary = dq.dialogues_by_id.get(dq.active_dialogue_id, {})
	var out := ""
	for nid in (d.get("nodes", {}) as Dictionary).keys():
		out += str(d["nodes"][nid].get("text", "")) + "|"
	return out


## 一路按“继续”直到出现选项（最后一页没有选项也没有动作时停下，不关对话）
static func _advance_to_choices(dq: DialogueQuestManager) -> bool:
	for _i in range(30):
		if not dq.is_dialogue_open:
			return false
		if not dq.active_dialogue_choices.is_empty():
			return true
		var node := _current_node(dq)
		if str(node.get("next", "")) == "" and str(node.get("action", "")) == "":
			return false
		dq.advance_dialogue()
	return false


static func _find_choice(dq: DialogueQuestManager, sub: String) -> int:
	_advance_to_choices(dq)
	for i in range(dq.active_dialogue_choices.size()):
		if str(dq.active_dialogue_choices[i].get("label", "")).contains(sub):
			return i
	return -1


static func _pick(dq: DialogueQuestManager, idx: int) -> void:
	_advance_to_choices(dq)
	if idx >= 0:
		dq.select_choice(idx)


## 走演武场 → 登台比武 → 真正进入战棋；win 时打倒对手，否则直接撤出战斗（算输）
static func _fight_bout_via_ui(main_node: Node, dir: SectStoryDirector, dq: DialogueQuestManager, win: bool) -> Dictionary:
	var tree := main_node.get_tree()
	var bm: BattleManager = main_node.get("battle_manager")
	var out := {"entered": false, "encounter": "", "foes": "", "hp": 0, "intro": "", "after": "", "sprite": "", "intro_portrait": ""}
	dir.interact_facility(REGION, "taiji_courtyard")
	out["intro"] = _all_pages(dq)
	out["intro_portrait"] = dq.active_portrait_file
	_pick(dq, _find_choice(dq, "登台"))
	await tree.process_frame
	await tree.process_frame
	out["entered"] = bool(main_node.get("in_battle_mode"))
	out["encounter"] = bm.current_encounter
	var names: Array[String] = []
	for d in bm.dummies:
		names.append(d.unit_name)
		out["hp"] = d.max_hp
		out["sprite"] = d.sprite_variant
	out["foes"] = ",".join(names)
	if win:
		for d in bm.dummies:
			d.apply_damage(99999, true, bm.hero.position)
		bm._check_battle_end()
	main_node.call("_exit_battle_immediate")
	await tree.process_frame
	await tree.process_frame
	out["after"] = _all_pages(dq)
	dq.close_dialogue()
	return out


static func _bad_content_errors(live: SectStoryDirector) -> Array[String]:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SectStoryDirector.CONTENT_PATH))
	var w: Dictionary = raw["sects"][SID]
	w["arc"]["arena"]["bouts"][0]["encounter"] = "no_such_encounter"
	w["hunt"]["chance"] = 1.5
	w["hunt"]["lose_silver_pct"] = 120
	w["graduation"]["pass_score"] = 99
	w["arc"]["verdicts"] = [{"id": "wrong"}]
	w["trial"]["battle"]["win_scene"] = "no_such_scene"
	w["trial"]["steps"][0]["cond"] = "sect:wudang:no_such_word"
	w["npc_spots"][1]["region_id"] = "T01_watertown_proto"
	w["lines"]["gate_greet"] = "这一句话故意写得非常非常长，长到超过对话框单页四十五个字的上限，用来验证校验器能不能抓住它。"
	w["dailies"]["wd_alchemy_watch"]["facility"] = "no_such_room"
	(w["dailies"] as Dictionary).erase("wd_taiji_sparring")
	var d := SectStoryDirector.new()
	d.sect_manager = live.sect_manager
	d.dq = live.dq
	d.router = live.router
	d.martial = live.martial
	d.conditions = live.conditions
	d.scene_exists = live.scene_exists
	d.load_content_dict(raw)
	var errs := d.validate_data()
	d.free()
	return errs
