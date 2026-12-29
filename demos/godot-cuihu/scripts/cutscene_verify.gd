class_name CutsceneVerify
extends RefCounted

## 看板 #39 无头门禁：--verify-cutscene
## 数据写法、走近开演、锁操作和藏界面、翻对白、跳过不漏结果、三个选项、战前战后衔接、两个来向、切图打断。

const T01 := "T01_watertown_proto"
const T02 := "T02_heifeng_road_proto"
const ENC := "enc_bandit_heifeng_squad"
const QUEST := "q_bounty_heifeng_road"
const DT := 1.0 / 30.0
const BODY_R := 0.2 # 脚下占地半径

static var _props: Dictionary = {} # 物件名 -> 世界包围盒
static var _clips: Dictionary = {}


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[CS_OK] %s %s" % [label, detail])
		else:
			print("[CS_FAIL] %s FAILED %s" % [label, detail])
			failures.append(label)

	var cs: CutscenePlayer = main_node.get("cutscene_player")
	var player: PlayerController = main_node.get("player")
	var router: WorldRouter = main_node.get("world_router")
	var dq: DialogueQuestManager = main_node.get("dialogue_quest_manager")
	var gs: GameStateStore = main_node.get("game_state")
	var bm: BattleManager = main_node.get("battle_manager")
	var hud: CuihuHUD = main_node.get("hud")
	var menu: MenuPages = main_node.get("menu_pages")
	var save: SaveManager = main_node.get("save_manager")
	cs.set_process(false) # 时间全由门禁推进

	# ---------- 1. 数据
	check.call(cs.never_leaving().is_empty(), "everyone_on_the_map_can_leave", str(cs.never_leaving()))
	var errs := cs.validate_data()
	check.call(errs.is_empty(), "data_valid", str(errs))
	for sid: String in cs.scenes:
		cs.scenes[sid]["steps"].append({"do": "say", "who": "nobody", "text": "字".repeat(46)})
		var bad := cs.validate_data()
		cs.scenes[sid]["steps"].pop_back()
		check.call(bad.size() == 2, "validator_catches_bad_step_" + sid, str(bad))
	cs.scenes["cv_yard"]["steps"].append({"do": "pose", "who": ["hero", "zhao"], "pose": "down"}) # 赵镖头没有趴着的图
	var no_art := cs.validate_data()
	cs.scenes["cv_yard"]["steps"].pop_back()
	check.call(no_art.size() == 1 and no_art[0].contains("zhao"), "validator_wants_prone_art", str(no_art))
	check.call(not cs.auto_trigger, "auto_trigger_off_in_tool_runs")
	check.call(FileAccess.get_file_as_string("res://assets/textures/emote_bubbles.png.import").contains("detect_3d/compress_to=0"), "emote_texture_stays_lossless")

	# ---------- 2. 站台演员
	check.call(cs.actors.is_empty(), "no_cast_in_cuihu")
	router.travel_to(T02, "from_east", true)
	check.call(_ids(cs) == ["blade", "leibiao", "spear"], "bandits_stand_on_road", str(_ids(cs)))
	router.travel_to(T01, "default", true)
	check.call(cs.actors.is_empty(), "cast_leaves_with_region")

	# ---------- 3. 走近开演
	cs.auto_trigger = true
	router.travel_to(T02, "from_east", true)
	check.call(not cs.check_triggers() and not cs.is_playing, "far_away_does_not_trigger")
	player.set_pose(Vector3(5.5, 0.65, 1.7), 1, 0)
	dq.open_dialogue_for_npc("npc_escort_zhao")
	check.call(not cs.check_triggers(), "open_dialogue_blocks_trigger")
	dq.close_dialogue()
	check.call(cs.check_triggers() and cs.scene_id == "heifeng_robbery" and cs.side == "east", "walking_in_starts_scene")
	check.call(player.controls_locked and not hud.visible and not dq.ui_layer.visible and cs.ui.visible and not hud.is_hud_hidden, "scene_locks_player_and_hides_hud")
	var zhao: Node3D = dq.active_npc_entries[0]["node"]
	check.call(not zhao.visible and cs.actors.has("zhao") and cs.actors.has("hero"), "npc_replaced_by_stand_in")
	check.call(not save.can_save() and not menu.can_open(), "no_saving_mid_scene")
	_press(main_node, KEY_P)
	_press(main_node, KEY_O)
	_press(main_node, KEY_K)
	check.call(not menu.is_open, "scene_swallows_hotkeys")

	# ---------- 4. 镜头、走位、翻对白
	_run_to(cs, "say")
	check.call(cs.camera_active and cs.ui.view.visible and cs.ui.view.name_lbl.text == "黑风刀客", "first_line_after_camera_move", cs.ui.view.name_lbl.text)
	var pose := cs.camera_pose()
	check.call(absf((pose["pos"] as Vector3).distance_to(pose["target"]) - 11.0) < 0.05, "camera_reaches_shot", str(pose))
	await tree.process_frame
	check.call((main_node.get("cam_cur_pos") as Vector3).is_equal_approx(cs.camera_pose()["pos"]), "main_camera_follows_scene")
	check.call(player.position.distance_to(Vector3(5.2, 0.65, 1.6)) < 0.05 and not (cs.actors["hero"] as CutsceneActor).moving, "hero_reaches_mark", str(player.position))
	check.call(not cs.ui.view.is_text_complete(), "text_types_out")
	_press(main_node, KEY_E)
	check.call(cs.ui.view.is_text_complete() and cs._waiting == "say", "first_press_completes_line")
	_press(main_node, KEY_E)
	check.call(cs._waiting == "", "second_press_moves_on")
	var guard := 0
	var clipped := ""
	while cs._waiting != "choice" and guard < 3000:
		guard += 1
		cs.tick(DT)
		if cs._waiting == "say" and cs.ui.view.is_text_complete():
			cs.advance()
		if cs.ui.view.visible and cs.ui.view.text_lbl.get_line_count() > 3:
			clipped = cs.ui.view.text_lbl.text
	check.call(cs._waiting == "choice" and cs.ui.view.choice_rows.size() == 3, "reaches_three_choices", "ticks=%d" % guard)
	check.call(clipped == "", "lines_fit_box", clipped)
	check.call(cs.ui.view.visible and cs.ui.view.text_lbl.text.contains("把命搁这儿"), "last_line_stays_with_choices")
	var played := _positions(cs)
	_press(main_node, KEY_ESCAPE)
	check.call(cs._waiting == "choice" and not menu.is_open, "esc_does_not_skip_choice")
	_press(main_node, KEY_S)
	check.call(cs.ui.view.choice_index == 1, "down_moves_selection")

	# ---------- 4b. 连按 E 不会误选，停手后才收
	for i in range(30):
		_press(main_node, KEY_E)
		cs.tick(DT)
	_press(main_node, KEY_1)
	cs.ui.choice_clicked.emit(0)
	check.call(cs._waiting == "choice", "mashing_e_does_not_pick")
	for i in range(13):
		cs.tick(DT)
	check.call(cs.ui.view.confirm_ready(), "confirm_works_after_pause")
	cs.ui.advance_clicked.emit()
	check.call(cs._waiting == "choice" and not cs.ui.skip_btn.visible, "clicking_empty_space_does_not_pick")

	# ---------- 4c. 立绘：有半身像的换成立绘，没有的用菱形像素头像；自动播放只翻对白
	check.call(SpeechView.bust_for("portrait_npc_wudang_qingxu.png") == "npc_wudang_qingxu" and SpeechView.bust_for("hero_face") == "hero_swordsman" and SpeechView.bust_for("portrait_nobody.png") == "", "bust_found_by_portrait_name")
	for mood: String in ["laugh", "stern", "shock", "hurt"]:
		var hero_file := CutscenePlayer._mood_file("hero_face", mood)
		var hero_bust := SpeechView.bust_for(hero_file)
		var hero_tex := load(SpeechView.BUST_DIR % hero_bust) as Texture2D if hero_bust != "" else null
		check.call(hero_bust == "hero_swordsman_" + mood and hero_tex != null and hero_tex.get_size() == Vector2(768, 1024) and cs._portrait(hero_file) != null, "hero_mood_bust_" + mood, hero_bust)
	check.call(CutscenePlayer._mood_file("hero_face", "fierce") == "hero_face", "undrawn_mood_keeps_usual_portrait")
	check.call(cs.ui.view.portrait_frame.visible != cs.ui.view.bust_rect.visible, "speaker_shows_one_portrait")
	check.call(not cs.ui.auto_btn.visible, "no_auto_on_choices")

	# ---------- 5. 退开：不打、站回原位、能再来
	_press(main_node, KEY_3)
	_play_through(cs)
	check.call(not cs.is_playing and not player.controls_locked and hud.visible and dq.ui_layer.visible and not cs.camera_active, "leave_gives_control_back")
	check.call(player.position.distance_to(Vector3(9.0, 0.65, 1.7)) < 0.05 and not cs.check_triggers(), "leave_walks_out_of_zone", str(player.position))
	check.call((cs.actors["leibiao"] as CutsceneActor).position.is_equal_approx((cs.actors["leibiao"] as CutsceneActor).home), "bandits_back_home")
	check.call(zhao.visible and not cs.actors.has("zhao") and not cs.actors.has("hero") and player.get_node_or_null("Emote") == null, "stand_ins_removed")
	check.call(not router.is_encounter_cleared(ENC) and dq.toast_panel.visible, "leave_keeps_encounter")

	# ---------- 6. 再来一次走短版；跳过和看完的结果一致
	player.set_pose(Vector3(5.5, 0.65, 1.7), 1, 0)
	cs.check_triggers()
	_run_to(cs, "say")
	check.call(cs.ui.view.text_lbl.text.contains("又转回来"), "second_visit_short_version", cs.ui.view.text_lbl.text)
	_press(main_node, KEY_A)
	var before_auto := cs.step_index
	for i in range(400):
		if cs._waiting == "choice":
			break
		cs.tick(DT)
	check.call(cs.auto_play and cs._waiting == "choice" and cs.step_index > before_auto, "auto_stops_at_choice")
	check.call(cs.ui.view.visible and cs.ui.view.choice_rows.size() == cs._options.size() and cs.ui.view.text_lbl.text.contains("又转回来"), "choices_after_goto_are_on_screen")
	cs.toggle_auto()
	cs.abort()
	# 同一段用手按，两种再来的说法都要能走到选项、停手后选得中
	for beaten: bool in [false, true]:
		gs.set_flag("cs_heifeng_met", not beaten)
		gs.set_flag("cs_heifeng_beaten", beaten)
		cs.sync_cast()
		player.set_pose(Vector3(5.5, 0.65, 1.7), 1, 0)
		cs.check_triggers()
		for i in range(400):
			if cs._waiting == "choice":
				break
			_press(main_node, KEY_E)
			cs.tick(DT)
		var shown := cs._waiting == "choice" and cs.ui.view.visible and not cs.ui.view.choice_rows.is_empty()
		cs.tick(1.0) # 停手
		_press(main_node, KEY_E)
		check.call(shown and cs._waiting != "choice", "repeat_visit_by_hand_%s" % ("beaten" if beaten else "met"), cs._waiting)
		cs.abort()
	gs.set_flag("cs_heifeng_beaten", false)
	# 第一次来有好几句对白：开着自动、一个键不按，也要一句句翻到选项
	gs.set_flag("cs_heifeng_met", false)
	cs.sync_cast()
	player.set_pose(Vector3(5.5, 0.65, 1.7), 1, 0)
	cs.check_triggers()
	cs.toggle_auto()
	var turned: Array[String] = []
	for i in range(3000):
		if not cs.is_playing or cs._waiting == "choice":
			break
		cs.tick(DT)
		if cs._waiting == "say" and not turned.has(cs.ui.view.text_lbl.text):
			turned.append(cs.ui.view.text_lbl.text)
	check.call(turned.size() >= 3 and cs._waiting == "choice" and cs.ui.view.visible, "auto_turns_every_line_by_itself", "%d 句" % turned.size())
	cs.toggle_auto()
	cs.abort()
	check.call(not cs.is_playing and not player.controls_locked and hud.visible, "abort_restores_everything")
	gs.set_flag("cs_heifeng_met", false)
	cs.sync_cast()
	player.set_pose(Vector3(5.5, 0.65, 1.7), 1, 0)
	cs.check_triggers()
	cs.tick(DT)
	_press(main_node, KEY_ESCAPE)
	check.call(cs._waiting == "choice" and bool(gs.get_flag("cs_heifeng_met", false)) and cs.ui.view.text_lbl.text.contains("把命搁这儿"), "skip_stops_at_choice")
	var worst := 0.0
	var now := _positions(cs)
	for id: String in played:
		worst = maxf(worst, (played[id] as Vector3).distance_to(now[id]))
	check.call(worst < 0.01, "skip_lands_on_same_marks", "worst=%.3f" % worst)

	# ---------- 7. 诈他一诈：气血减一成进战斗；打输有收尾
	var full_hp := _boss_hp(bm)
	cs.choose(1)
	_play_through(cs)
	check.call(bool(main_node.get("in_battle_mode")) and bm.current_encounter == BattleManager.ENCOUNTER_BANDITS and not cs.is_playing, "bluff_enters_battle")
	check.call(absf(bm.dummies[0].max_hp - full_hp * 0.9) <= 1.0, "bluff_weakens_bandits", "%d / %d" % [bm.dummies[0].max_hp, full_hp])
	check.call(not cs.ui.visible and not cs._actor_root.is_visible_in_tree(), "scene_hidden_in_battle")
	bm.phase = BattleManager.Phase.DEFEAT
	main_node.call("_exit_battle_immediate")
	check.call(cs.is_playing and cs.scene_id == "heifeng_beaten" and player.controls_locked, "defeat_plays_aftermath")
	_play_through(cs)
	check.call(not cs.is_playing and not player.controls_locked and hud.visible and hud.root_panel.visible and not router.is_encounter_cleared(ENC) and not cs.check_triggers(), "defeat_leaves_player_outside")
	player.set_pose(Vector3(5.5, 0.65, 1.7), 1, 0)
	cs.check_triggers()
	cs.skip()
	check.call(cs._waiting == "choice" and cs._options.size() == 2 and cs.ui.view.text_lbl.text.contains("又是你"), "rematch_line_and_no_second_bluff", str(cs._options.size()))

	# ---------- 8. 正面打赢：收尾、当面交付悬赏、路障和劫匪都撤
	var silver := gs.silver
	cs.choose(0)
	cs.skip()
	check.call(bool(main_node.get("in_battle_mode")) and bm.dummies[0].max_hp == full_hp, "fight_uses_full_strength", str(bm.dummies[0].max_hp))
	for d in bm.dummies:
		d.apply_damage(99999, true, bm.hero.position)
	bm._check_battle_end()
	main_node.call("_exit_battle_immediate")
	check.call(cs.is_playing and cs.scene_id == "heifeng_rescue", "victory_plays_aftermath")
	cs.skip()
	check.call(not cs.is_playing and not player.controls_locked and dq.get_quest_status(QUEST) == DialogueQuestManager.QuestStatus.COMPLETED, "skipping_still_pays_out")
	check.call(gs.silver - silver == 180 and dq.toast_panel.visible, "reward_granted_once", str(gs.silver - silver))
	check.call(cs.actors.is_empty() and router.is_encounter_cleared(ENC) and zhao.visible, "bandits_gone_after_win")
	player.set_pose(Vector3(0.0, 0.65, 1.7), 1, 0)
	check.call(not cs.check_triggers() and not cs.play_for_encounter("no_such_encounter"), "cleared_road_stays_quiet")
	router.travel_to(T01, "default", true)
	router.travel_to(T02, "from_east", true)
	check.call(cs.actors.is_empty(), "bandits_stay_gone")

	# ---------- 9. 从西边来：站位换边；路上经过的点都在能走的地方
	dq.quest_states[QUEST]["status"] = DialogueQuestManager.QuestStatus.ACTIVE # 悬赏交过了就不会再劫镖
	router.cleared_encounters.erase(ENC)
	for f: String in ["cs_heifeng_met", "cs_heifeng_beaten", "cs_heifeng_bluffed"]:
		gs.set_flag(f, false)
	router.travel_to(T01, "default", true)
	router.travel_to(T02, "from_west", true)
	player.set_pose(Vector3(-10.3, 0.65, 1.8), 2, 0)
	check.call(cs.check_triggers() and cs.side == "west", "west_side_triggers")
	_run_to(cs, "choice")
	var boss := cs.actors["leibiao"] as CutsceneActor
	check.call(boss.position.x < -5.0 and boss.position.x > player.position.x and boss.row == 1, "west_side_marks", str(boss.position))
	check.call(_marks_walkable(cs), "marks_on_walkable_ground")
	router.travel_to(T01, "default", true)
	check.call(not cs.is_playing and not player.controls_locked and hud.visible and cs.actors.is_empty() and not cs.ui.visible, "travel_aborts_scene_cleanly")
	check.call(cs._actor_root.get_child_count() == 0 and cs._hidden_npcs.is_empty() and cs._tasks.is_empty(), "nothing_left_behind")

	# ---------- 9b. 每段演出东西两头各走一遍，谁都不能穿过东西
	for from: String in ["east", "west"]:
		for id: String in ["heifeng_robbery", "heifeng_robbery", "heifeng_beaten", "heifeng_rescue", "heifeng_toll", "heifeng_toll_lost", "heifeng_toll_won"]: # 第二遍劫镖走短版
			gs.set_flag(EscortFate.FLAG_MISSED, id.begins_with("heifeng_toll"))
			router.cleared_encounters.erase(ENC)
			dq.quest_states[QUEST]["status"] = DialogueQuestManager.QuestStatus.ACTIVE
			router.travel_to(T01, "default", true)
			router.travel_to(T02, "from_" + from, true)
			if id in ["heifeng_rescue", "heifeng_toll_won"]: # 打赢后路障已经撤了
				router.active_region_script_ref.call("set_encounter_cleared", ENC, true)
			elif cs.scene_id != id:
				gs.set_flag("cs_heifeng_met", false)
				gs.set_flag("cs_heifeng_beaten", false)
			player.set_pose(Vector3(5.5 if from == "east" else -10.3, 0.65, 1.7), 0, 0)
			_collect_props(router.active_region_node)
			cs.play(id, from)
			_run_to(cs, "choice")
			if cs.is_playing:
				cs.choose(cs._options.size() - 1) # 先退开
				_play_through(cs)
	gs.set_flag(EscortFate.FLAG_MISSED, false)
	router.travel_to(T01, "default", true)
	for c: String in _clips:
		print("[CS_CLIP] %s @ %s" % [c, _clips[c]])
	check.call(_clips.is_empty() and _props.size() > 10, "nobody_walks_through_things", "%d 处，物件 %d 个" % [_clips.size(), _props.size()])

	# ---------- 10. 不带遭遇的演出：只播一次、两组人同台、从对话里开演（临时数据）
	var steps := [{"do": "say", "who": "a", "text": "来了？"}]
	for g: String in ["one", "two"]:
		cs.casts[g] = {"region": T01, "actors": {"hero": {"player": true}, "a": {"enemy": "blade", "name": "甲", "pos": [0.5, 2.2]}}, "marks": {}}
		cs.scenes[g] = {"cast": g, "steps": steps}
	var trig := {"id": "t", "region": T01, "scene": "one", "x": [-50, 50], "z": [-50, 50]}
	cs.triggers.append(trig)
	check.call(cs.validate_data().size() == 1, "validator_catches_endless_replay", str(cs.validate_data()))
	trig["once"] = true
	check.call(cs.validate_data().is_empty(), "once_trigger_is_valid", str(cs.validate_data()))
	cs.sync_cast()
	check.call(cs.groups.size() == 2 and cs._actor_root.get_child_count() == 2, "two_casts_share_a_map")
	check.call(cs.check_triggers() and cs.cast_id == "one", "once_trigger_plays")
	_play_through(cs)
	check.call(not cs.is_playing and not cs.check_triggers() and bool(gs.get_flag("cs_seen_one", false)), "once_trigger_plays_once")
	check.call(cs.groups.size() == 2, "casts_stay_after_scene")
	var envoy: Dictionary = dq.dialogues_by_id["dlg_envoy_intro"]["nodes"]
	var first: Dictionary = envoy[dq.dialogues_by_id["dlg_envoy_intro"]["start_node"]]
	var kept := first.duplicate(true)
	first.erase("choices")
	first.merge({"action": "cutscene:nope", "next": ""}, true)
	check.call(cs.validate_data().size() == 1, "validator_catches_unknown_scene_in_dialogue", str(cs.validate_data()))
	first["action"] = "cutscene:two"
	dq.open_dialogue("npc_sect_envoy", "dlg_envoy_intro")
	check.call(not cs.is_playing, "scene_waits_for_dialogue")
	dq.advance_dialogue()
	menu.open("quest")
	check.call(not dq.is_dialogue_open and menu.is_open and not cs.start_queued(), "scene_waits_for_open_page")
	cs._queued_scene = "" # 换成关着页面再说一遍
	menu.close()
	dq.open_dialogue("npc_sect_envoy", "dlg_envoy_intro")
	dq.advance_dialogue()
	cs.start_queued()
	check.call(cs.is_playing and cs.scene_id == "two" and player.controls_locked and not dq.is_dialogue_open, "dialogue_starts_scene")
	_play_through(cs)
	check.call(not cs.is_playing and not player.controls_locked, "dialogue_scene_gives_control_back")
	first.clear()
	first.merge(kept)

	# 读档后站场的人跟着旗标走：演前的档人回来，演后的档人撤掉
	cs.casts["one"]["unless_flag"] = "cs_seen_one"
	cs.sync_cast()
	check.call(not cs.groups.has("one"), "seen_cast_leaves")
	var after: String = SaveManager.MANUAL_SLOTS[1]
	var before: String = SaveManager.MANUAL_SLOTS[0]
	save.save_slot(after)
	gs.set_flag("cs_seen_one", false)
	save.save_slot(before)
	gs.set_flag("cs_seen_one", true)
	save.load_slot(before, true)
	await tree.process_frame
	check.call(cs.groups.has("one") and not bool(gs.get_flag("cs_seen_one", false)), "loading_earlier_save_brings_cast_back")
	save.load_slot(after, true)
	await tree.process_frame
	check.call(not cs.groups.has("one") and bool(gs.get_flag("cs_seen_one", false)), "loading_later_save_removes_cast")
	for slot: String in [before, after]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save.slot_path(slot)))

	# 两行对白带选项不叠字；跳过时劈刀的收势不丢；选项全藏起来也不卡死
	cs.scenes["two"]["steps"] = [
		{"do": "swing", "who": "a"},
		{"do": "say", "who": "a", "text": "字".repeat(45)},
		{"do": "choice", "options": [{"label": "好", "goto": "x"}]},
		{"do": "label", "id": "x"},
	]
	cs.play("two", "east")
	cs.skip()
	check.call((cs.actors["a"] as CutsceneActor).pose == "guard", "skipped_swing_keeps_final_pose")
	await tree.process_frame
	var v := cs.ui.view
	var low_row := v.choice_rows[-1].get_global_rect()
	check.call(v.text_lbl.get_line_count() >= 2 and v.text_lbl.get_line_count() * v.text_lbl.get_line_height() < v.text_lbl.size.y
		and not low_row.intersects(v.text_lbl.get_global_rect()), "long_line_does_not_overlap_choices", "%d 行 %s / %s" % [v.text_lbl.get_line_count(), low_row, v.text_lbl.get_global_rect()])
	cs.choose(0)
	_play_through(cs)
	cs.scenes["two"]["steps"] = [{"do": "choice", "options": [{"label": "好", "goto": "x", "unless_flag": "cs_seen_one"}]}, {"do": "label", "id": "x"}]
	check.call(cs.validate_data().size() == 1, "validator_wants_one_permanent_choice", str(cs.validate_data()))
	for g: String in ["one", "two"]:
		cs.casts.erase(g)
		cs.scenes.erase(g)
	cs.triggers.erase(trig)

	_check_fx(main_node, cs, check)

	if failures.is_empty():
		print("[CS_VERIFY_PASS] All %d cutscene checks passed!" % int(stats["passed"]))
	else:
		print("[CS_VERIFY_FAIL] %d failures, %d passed: %s" % [failures.size(), int(stats["passed"]), str(failures)])
	await tree.process_frame
	tree.quit(0 if failures.is_empty() else 1)


static func _ids(cs: CutscenePlayer) -> Array:
	var ids := cs.actors.keys()
	ids.sort()
	return ids


static func _positions(cs: CutscenePlayer) -> Dictionary:
	var out := {}
	for id: String in cs.actors:
		out[id] = (cs.actors[id] as CutsceneActor).get_pos()
	return out


static func _boss_hp(bm: BattleManager) -> int:
	return int((EnemyAI.get_encounter(BattleManager.ENCOUNTER_BANDITS)["units"][0] as Dictionary)["hp"])


## 推进到指定的等待状态，途中自动翻对白
static func _run_to(cs: CutscenePlayer, waiting: String) -> void:
	for i in range(3000):
		if not cs.is_playing or cs._waiting == waiting:
			return
		cs.tick(DT)
		_note_clips(cs)
		if cs._waiting == "say" and waiting != "say":
			cs.advance()


static func _play_through(cs: CutscenePlayer) -> void:
	for i in range(4000):
		if not cs.is_playing:
			return
		cs.tick(DT)
		_note_clips(cs)
		if cs._waiting == "say":
			cs.advance()


## 会动的光影（看板 #128）：说话时不停、推得动、跳过去结果一样、收场不留东西、亮度还回去
static func _check_fx(main_node: Node, cs: CutscenePlayer, check: Callable) -> void:
	var atmo: AtmosphereSystem = main_node.get("atmosphere_system")
	var p := (main_node.get("player") as PlayerController).position
	var at := func(dx: float) -> Array: return [p.x + dx, p.z]
	cs.casts["_fx"] = {"region": (main_node.get("world_router") as WorldRouter).current_region_id, "marks": {}, "actors": {
		"hero": {"player": true}, "foe": {"sheet": "npc_wudang_disciple", "name": "弟子", "pos": at.call(2.0), "facing": "left"},
		"crowd": {"sheet": "npc_wudang_disciple", "name": "弟子", "pos": at.call(3.0), "facing": "left", "only": ["_other"]},
		"thug": {"enemy": "wudang_ironarm", "name": "打手", "pos": at.call(4.0), "facing": "left", "only": ["_other"]}}}
	cs.scenes["_other"] = {"cast": "_fx", "steps": [{"do": "ring", "at": "crowd"}]}
	cs.scenes["_fx"] = {"cast": "_fx", "steps": [
		{"do": "face", "who": "hero", "at": "foe"}, {"do": "fire", "id": "a", "at": at.call(-1.0)}, {"do": "fire", "id": "b", "at": at.call(1.0), "shadow": false},
		{"do": "dim", "to": 0.8, "time": 0.4}, {"do": "gather", "who": "foe", "color": "ice", "time": 0.4}, {"do": "gather", "who": "foe", "off": true},
		{"do": "ring", "at": "foe", "color": "ice"}, {"do": "pose", "who": "foe", "pose": "kneel"},
		{"do": "clash", "who": ["hero", "foe"], "color": ["gold", "ice"], "push": 0.5}, {"do": "say", "who": "foe", "text": "……"},
		{"do": "clash", "who": ["hero", "foe"], "color": ["gold", "ice"], "push": 0.2, "time": 0.4}, {"do": "fire", "id": "b", "off": true},
		{"do": "choice", "options": [{"label": "收手", "goto": "x"}]}, {"do": "label", "id": "x"}, {"do": "clash"}, {"do": "say", "who": "foe", "text": "……"}]}
	check.call(cs.validate_data().is_empty(), "fx_steps_are_valid", str(cs.validate_data()))
	(cs.scenes["_fx"]["steps"] as Array).append_array([{"do": "clash", "who": ["hero"], "color": ["gold"]}, {"do": "gather", "who": "foe", "color": "plaid"}, {"do": "dim", "to": 2}, {"do": "fire", "id": "c"}, {"do": "pose", "who": "crowd", "pose": "kneel"}, {"do": "pose", "who": "hero", "pose": "kneel"},
		{"do": "dim"}, {"do": "gather", "who": "foe", "color": ["gold", "ice"]}, {"do": "ring", "at": "crowd"}])
	cs.casts["_fx"]["actors"]["crowd"]["only"].append("_nowhere")
	var bad := cs.validate_data()
	check.call(bad.size() == 10, "validator_catches_bad_fx_steps", str(bad))
	cs.casts["_fx"]["actors"]["crowd"]["only"].pop_back()
	(cs.scenes["_fx"]["steps"] as Array).resize(16)

	var settle := func(sec: float) -> void:
		for i in range(int(sec / DT)):
			cs.tick(DT)
			atmo._process(DT)
	cs.play("_fx")
	check.call(not cs.actors.has("crowd") and not cs.actors.has("thug") and not cs.is_cast_standing("_fx"), "extras_only_come_to_their_scene")
	settle.call(2.2)
	check.call(cs._waiting == "say" and cs.fx.clash_on() and cs.fx._fires.size() == 2 and atmo.get_cinematic_dim() > 0.75, "fx_keeps_going_while_talking", "dim=%.2f" % atmo.get_cinematic_dim())
	check.call((cs.fx._fires["a"]["light"] as Light3D).shadow_enabled and not (cs.fx._fires["b"]["light"] as Light3D).shadow_enabled, "fire_shadow_can_be_off")
	var beam := (cs.fx._clash["core"] as Node3D).global_position.x
	settle.call(0.2)
	check.call((cs.fx._clash["core"] as Node3D).global_position.x != beam and cs.fx._clash["lc"].light_energy > 0.0, "clash_light_moves")
	check.call((cs.actors["foe"] as CutsceneActor)._sheet == "hurt", "hurt_pose_shown")
	cs.advance()
	cs.advance()
	settle.call(0.8)
	var pushed := (cs.fx._clash["core"] as Node3D).global_position.x
	check.call(cs._waiting == "choice" and pushed < beam - 0.2 and cs.fx._fires.size() == 1, "clash_gets_pushed_over", "%.2f -> %.2f" % [beam, pushed])
	cs.choose(0)
	settle.call(0.1)
	check.call(not cs.fx.clash_on(), "clash_ends")
	cs.skip()
	settle.call(2.0)
	check.call(not cs.is_playing and cs.fx.fx_count() == 0 and atmo.get_cinematic_dim() < 0.001 and cs.camera_shake() == Vector3.ZERO, "fx_all_gone_and_light_back")

	cs.play("_fx")
	cs.skip() # 一上来就跳：到选项为止，该亮着的都亮着
	settle.call(0.1)
	check.call(cs._waiting == "choice" and cs.fx.clash_on() and cs.fx._fires.size() == 1 and is_equal_approx(float(cs.fx._clash["at"]), 0.2) and atmo.get_cinematic_dim() > 0.75, "skip_lands_on_same_stage")
	var clean := func() -> bool: return cs.fx.fx_count() == 0 and atmo.get_cinematic_dim() < 0.001 and not cs.is_playing # 当场就要干净，不等它慢慢亮
	cs.abort()
	check.call(clean.call(), "abort_cleans_fx_at_once")

	cs.play("_fx")
	settle.call(2.2)
	cs._waiting = "battle" # 等真进了战斗才收场的那条路
	cs._finish()
	(main_node.get("player") as PlayerController).controls_locked = false
	check.call(clean.call(), "battle_starts_without_dim")

	cs.play("_fx")
	settle.call(2.2)
	cs.advance()
	cs.advance()
	settle.call(0.1)
	cs.skip() # 正推着的时候跳过
	check.call(cs._waiting == "choice" and is_equal_approx(float(cs.fx._clash["at"]), 0.2), "skip_mid_push_lands_on_goal", str(cs.fx._clash.get("at")))
	cs.abort()

	(cs.scenes["_fx"]["steps"] as Array).assign([{"do": "dim", "to": 0.8}, {"do": "dim", "to": 0, "time": 1.4, "async": true}, {"do": "wait", "time": 3.0}])
	cs.play("_fx")
	settle.call(0.3)
	var half := atmo.get_cinematic_dim()
	cs.skip() # 正亮回来的时候跳过
	check.call(half > 0.2 and clean.call(), "skip_while_brightening", "跳过前 %.2f" % half)

	(cs.scenes["_fx"]["steps"] as Array).assign([{"do": "dim", "to": 0.8, "time": 1.0, "async": true}, {"do": "wait", "time": 9.0}])
	cs.play("_fx")
	cs.tick(DT)
	cs.abort() # 刚说要压暗、还没暗下来就断了
	settle.call(0.5)
	check.call(clean.call(), "dim_cancelled_before_it_starts")

	(cs.scenes["_fx"]["steps"] as Array).assign([{"do": "dim", "to": 0.8, "time": 2.0, "async": true}, {"do": "wait", "time": 0.4}, {"do": "dim", "to": 0}, {"do": "wait", "time": 9.0},
		{"do": "choice", "options": [{"label": "好", "goto": "x"}]}, {"do": "label", "id": "x"}])
	cs.play("_fx")
	settle.call(0.8)
	cs.skip()
	check.call(cs._waiting == "choice" and atmo.get_cinematic_dim() < 0.001, "old_dim_does_not_come_back_on_skip", "%.2f" % atmo.get_cinematic_dim())
	cs.abort()

	(cs.scenes["_fx"]["steps"] as Array).assign([{"do": "dim", "to": 0.8}, {"do": "clash", "who": ["foe", "hero"], "color": ["ice", "gold"]}, {"do": "wait", "time": 9.0}])
	cs.play("_fx")
	settle.call(0.3)
	var blast := cs.fx._clash["blast"] as ShaderMaterial
	check.call(blast.get_shader_parameter("left_color") == CutsceneFx.COLORS["gold"][1], "clash_colours_follow_where_people_stand")
	(main_node.get("world_router") as WorldRouter).travel_to("T02_heifeng_road_proto", "from_east", true)
	check.call(clean.call(), "travel_cleans_fx_at_once")
	cs.scenes.erase("_other")
	cs.scenes.erase("_fx")
	cs.casts.erase("_fx")
	cs.groups.erase("_fx")


## 走动的人有没有穿过东西：地图里露出路面、半人高以上的物件，和站着不动的人
static func _note_clips(cs: CutscenePlayer) -> void:
	for id: String in cs.actors:
		var a := cs.actors[id] as CutsceneActor
		if not a.moving or not a.visible and a.player == null:
			continue
		var p := a.get_pos()
		for name: String in _props:
			var box: AABB = _props[name]
			if p.x > box.position.x - BODY_R and p.x < box.end.x + BODY_R and p.z > box.position.z - BODY_R and p.z < box.end.z + BODY_R:
				_clips["%s/%s/%s 穿过 %s" % [cs.scene_id, cs.side, id, name]] = Vector2(snappedf(p.x, 0.1), snappedf(p.z, 0.1))
		for other: String in cs.actors:
			var o := cs.actors[other] as CutsceneActor
			if other != id and not o.moving and (o.visible or o.player != null) and Vector2(p.x - o.get_pos().x, p.z - o.get_pos().z).length() < BODY_R * 2.0:
				_clips["%s/%s/%s 撞上 %s" % [cs.scene_id, cs.side, id, other]] = Vector2(snappedf(p.x, 0.1), snappedf(p.z, 0.1))


static func _collect_props(region: Node3D) -> void:
	_props.clear()
	for n in region.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if not m.is_visible_in_tree() or m.mesh == null:
			continue
		var box := m.global_transform * m.get_aabb()
		if box.size.x < 4.0 and box.size.z < 4.0 and box.position.y < 1.4 and box.end.y > 1.0:
			_props[str(region.get_path_to(m))] = box


static func _marks_walkable(cs: CutscenePlayer) -> bool:
	for v: Variant in (cs.casts["heifeng_robbery"]["marks"] as Dictionary).values():
		for p: Array in ((v as Dictionary).values() if v is Dictionary else [v]):
			if RegionHeifengRoad.sample_walkable_height(Vector2(float(p[0]), float(p[1]))) < -900.0:
				return false
	return true


static func _press(main_node: Node, key: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = down
		main_node.get_viewport().push_input(ev)
