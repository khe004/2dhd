class_name WudangPlayVerify
extends RefCounted

## 看板 #55 到 #58 无头门禁：--verify-wudang-play
## 武当的真打、日常、声望和过一天：拜师试剑（接满流云剑、两仪剑、太极剑三招，或逼对手认输）、切磋日常、出师和掌教过招；
## 十种差事每种多个情景、接连几天不重样；声望能领到实在的赏赐、旧存档换算不丢进度；
## 主界面一直说得出眼下该做什么。最后用自动出招模拟，保证每一场都打得过、又不是白送。

const SID := "wudang"
const REGION := "S05_wudang_mountain"
const GATE := "npc_wudang_disciple"
const MASTER := "npc_wudang_qingxu"
const ENFORCER := "npc_wudang_song"
const STEWARD := "npc_wudang_songhe"
const TRIAL := "wudang_trial_shen"
const SENIOR := "npc_wudang_shen"
const GRAD := "wudang_grad_qingxu"
const SIM_FIGHTS := 20
## 遭遇 -> [走到这一步时的本事, 自动出招 20 场最少赢几场, 赢的平均最多还剩百分之几气血]
const SIMS := {
	"wudang_stair_thugs": ["newbie", 18, 88],
	"wudang_trial_shen": ["newbie", 18, 88],
	"wudang_spar_disciple": ["outer", 18, 88],
	"wudang_gate_brawler": ["outer", 18, 88],
	"wudang_night_thief": ["outer", 18, 88],
	"wudang_spar_array": ["outer", 16, 80],
	"wudang_ferry_thugs": ["inner", 16, 80],
	"wudang_spar_song": ["inner", 14, 75],
	"wudang_arena_tiebi": ["inner", 14, 90], # 铁布衫现在真会用，守住不能打不过
	"wudang_grad_qingxu": ["graduate", 12, 80],
}

static var _main: Node
static var _dir: SectStoryDirector
static var _sm: SectManager
static var _dq: DialogueQuestManager
static var _bm: BattleManager
static var _gs: GameStateStore
static var _ms: MartialMeridianSystem


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[WDPLAY_OK] %s %s" % [label, detail])
		else:
			print("[WDPLAY_FAIL] %s FAILED %s" % [label, detail])
			failures.append(label)
	_bind(main_node)
	var hud: CuihuHUD = main_node.get("hud")
	var router: WorldRouter = main_node.get("world_router")
	router.travel_to(REGION, "from_mountain_gate", true)
	await tree.process_frame

	# ---------- 1. 数据
	var errs := _dir.validate_data()
	check.call(errs.is_empty(), "content_valid", str(errs))
	var s := _sm.get_sect(SID)
	var scenes := 0
	var thin := []
	var fights := 0
	for dd in s.dailies:
		var list: Array = _dir.content[SID]["dailies"][dd.daily_id]["scenes"]
		scenes += list.size()
		if list.size() < 3:
			thin.append(dd.daily_id)
		for sc in list:
			for o in sc["options"]:
				fights += 1 if o["grade"] == "battle" else 0
	check.call(s.dailies.size() >= 10 and thin.is_empty(), "ten_dailies_three_scenes_each", "%d 种 %d 个情景，%d 处能动手" % [s.dailies.size(), scenes, fights])

	# ---------- 2. 拜师：过了上山暗考就接三招，输了能马上再来，过了才能拜师
	_fresh()
	check.call(hud.day_guide_label.text.contains("山门牌坊"), "guide_sends_visitor_to_gate", hud.day_guide_label.text)
	_dir.pass_trial_steps(SID)
	_dir.import_state(JSON.parse_string(JSON.stringify(_dir.export_state())))
	_dir.refresh_day_guide()
	check.call(hud.day_guide_label.text.contains("沈青鸢"), "hidden_trial_survives_save", hud.day_guide_label.text)
	_dq.open_dialogue_for_npc(SENIOR)
	_choose("接她三招")
	await _frames(2)
	check.call(_in_battle(TRIAL) and _bm.dummies[0].sprite_variant == "wudang_shen" and _bm.hud.objective_label.text.contains("接满三招"), "trial_fight_starts", _bm.hud.objective_label.text)
	await _leave_battle(false)
	check.call(not _passed() and _dq.is_dialogue_open and WudangSectVerify._find_choice(_dq, "再来") >= 0, "losing_trial_offers_retry_at_once")
	_choose("再来")
	await _frames(2)
	_bm.set_simulation_frozen(true)
	_bm.set_combat_rng_override(0.99)
	var shen := _bm.dummies[0]
	var cast: Array[String] = []
	var not_yet := true
	for c: Vector2i in [Vector2i(0, 0), Vector2i(14, 10), Vector2i(7, 5)]: # 躲到哪个角落她都到得了
		not_yet = not_yet and _bm.phase != BattleManager.Phase.VICTORY
		_bm.hero.set_grid_cell(c, true)
		_bm.hero.set_facing_dir(Vector2i(1, 0))
		_bm.hero.hp = _bm.hero.max_hp if cast.size() < 2 else 3 # 第三招之前只剩一口气
		if cast.size() == 2: # 血还多一点的时候，正好留到一成半
			var floor_hp := ceili(_bm.hero.max_hp * 0.15)
			_bm.hero.hp = floor_hp + 10
			var ward := _bm.hero.ward
			_bm._resolve_bandit_hit(shen, _bm.hero, "wd_shen_taiji", EnemyAI.get_skill("wd_shen_taiji"), Vector2i(1, 0), {"damage": 0})
			check.call(_bm.hero.hp == floor_hp, "last_move_leaves_fifteen_percent", "hp=%d floor=%d" % [_bm.hero.hp, floor_hp])
			_bm.hero.set_grid_cell(c, true)
			_bm.hero.set_facing_dir(Vector2i(1, 0))
			_bm.hero.hp = 3
			_bm.hero.ward = ward
			var was := shen.grid_cell # 已经站在背后了：不起跳，转个身就出招
			shen.set_grid_cell(c - Vector2i(1, 0), true)
			shen.set_facing_dir(Vector2i(-1, 0))
			var stay := EnemyAI.plan_turn(shen, _bm)
			check.call(stay["leap_to"] == BattleGrid.INVALID_CELL and stay["dir"] == Vector2i(1, 0) and (stay["aoe"] as Array).has(c), "already_behind_just_turns", str(stay))
			shen.set_grid_cell(was, true)
		var r: Dictionary = await _bm._execute_bandit_turn(shen, true)
		cast.append(str(r["plan"]["skill_id"]))
		check.call((r["plan"]["aoe"] as Array).has(c), "move_%d_reaches_the_hero" % cast.size(), "%s 伤害 %d" % [cast.back(), r["damage"]])
	check.call(cast == ["wd_shen_liuyun", "wd_shen_liangyi", "wd_shen_taiji"], "three_moves_in_order", str(cast))
	check.call(shen.grid_cell == Vector2i(6, 5) and shen.facing_dir == Vector2i(1, 0), "last_move_lands_behind", str(shen.grid_cell))
	check.call(_bm.hero.is_alive and _bm.hero.hp == 3 and _bm.hero.min_hp == 0, "last_move_is_held_back", "hp=%d" % _bm.hero.hp)
	check.call(not_yet and _bm.phase == BattleManager.Phase.VICTORY and shen.is_alive, "taking_three_moves_passes")
	_bm.set_combat_rng_override(-1.0)
	_main.call("_exit_battle_immediate")
	await _frames(2)
	check.call(_passed() and WudangSectVerify._all_pages(_dq).contains("玉虚宫"), "trial_passed_after_fight")
	_dq.close_dialogue()
	check.call(hud.day_guide_label.text.contains("玉虚宫"), "guide_sends_to_master", hud.day_guide_label.text)

	# ---------- 3. 点到为止：打不死，打到认输线就停
	_enter("wudang_spar_disciple")
	var foe := _bm.dummies[0]
	foe.apply_damage(99999, true, _bm.hero.position)
	var standing := foe.is_alive and foe.hp == 1
	_bm._check_battle_end()
	check.call(standing and _bm.phase == BattleManager.Phase.VICTORY and foe.visible, "spar_foe_yields_and_stays_standing", "hp=%d" % foe.hp)
	_leave()
	_enter("wudang_spar_array")
	_bm.dummies[0].apply_damage(99999, true, _bm.hero.position)
	var over_early := _bm._check_battle_end()
	check.call(not over_early and not _bm.dummies[0].visible and _bm.dummies[1].is_alive, "one_of_two_yields_other_fights_on")
	_leave()
	_enter("wudang_spar_song") # 宋明远走路用场景 NPC 的图，出招有自己的表
	_bm.dummies[0].set_sheet("combat")
	_bm.dummies[0].set_frame(2)
	var fc: Vector2 = _bm.dummies[0].sprite_mat.get_shader_parameter("frame_coords")
	var qw := (_bm.dummies[0].sprite_mesh.mesh as QuadMesh).size.x
	check.call(int(fc.x) == 2 and is_equal_approx(qw, 128.0 * BattleUnit.PIXEL_SIZE), "song_strikes_with_own_combat_sheet", "col=%d w=%.2f" % [int(fc.x), qw])
	_leave()
	_enter(GRAD)
	_bm.dummies[0].set_sheet("combat")
	_bm.dummies[0].set_frame(2)
	fc = _bm.dummies[0].sprite_mat.get_shader_parameter("frame_coords")
	qw = (_bm.dummies[0].sprite_mesh.mesh as QuadMesh).size.x
	check.call(int(fc.x) == 2 and is_equal_approx(qw, 128.0 * BattleUnit.PIXEL_SIZE), "master_uses_combat_sheet", "col=%d w=%.2f" % [int(fc.x), qw])
	_bm.dummies[0].hp = int(_bm.dummies[0].max_hp * 0.6)
	check.call(str(EnemyAI.plan_turn(_bm.dummies[0], _bm)["skill_id"]) == "wd_taiji_guard", "guard_skill_from_data_is_used")
	_leave()

	# ---------- 4. 拜师后的第一天：领差 → 指引一件件带路 → 做完提示去静室 → 静坐到明日辰时
	_gs.set_morality(15)
	_dir.try_join(SID)
	_gs.world_calendar["shichen_index"] = 4
	check.call(hud.day_guide_label.text.contains("宋明远") and _dir.provide_indicator(ENFORCER) == "！", "guide_says_claim_duties", hud.day_guide_label.text)
	_dq.open_dialogue_for_npc(ENFORCER)
	var brief := WudangSectVerify._all_pages(_dq)
	_dq.close_dialogue()
	var today := _sm.dispatch_dailies(SID)
	var named := today.all(func(id: String) -> bool: return brief.contains(s.get_daily(id).label) and brief.contains("就在我这儿办" if _dir._daily_npc_role(SID, id) == "enforcer" else _dir.daily_place(SID, id)))
	check.call(named and hud.day_guide_label.text.contains("0/2"), "duties_come_with_places", brief + hud.day_guide_label.text)
	check.call(_dir.facility_prompt(REGION, "meditation_room", "").contains("静坐到明日"), "first_night_prompt")
	var day0 := _sm.current_day
	var ren0 := _sm.get_renown(SID)
	var last := {}
	for id in today.slice(0, 2):
		last = _dir._finish_daily(SID, id, "best")
	check.call(str(last["lines"]).contains("静室") and str(last["gain"]).contains("声望 +") and not str(last["lines"]).contains("声望 +"), "last_duty_says_what_next", str(last["lines"]))
	check.call(_sm.get_renown(SID) >= ren0 + 6 and _sm.current_day == day0 and int(_gs.world_calendar["shichen_index"]) == 8, "duties_pass_time_within_the_day", "声望 %d -> %d" % [ren0, _sm.get_renown(SID)])
	check.call(hud.day_guide_label.text.contains("静坐到明日"), "guide_says_rest", hud.day_guide_label.text)
	_dir.interact_facility("S05_wudang_mountain", "meditation_room")
	check.call(not _dq.is_dialogue_open and _sm.current_day == day0 + 1 and int(_gs.world_calendar["shichen_index"]) == 4, "rest_wakes_next_morning")
	# 弟子房的床铺：差事没办完先问，答应了才睡到第二天辰时；思过和外人睡不了
	var bed_prompt := _dir.facility_prompt("S05_wudang_dorm", "disciple_dorm", "")
	check.call(bed_prompt.contains("睡到明日") and _dir.facility_prompt(REGION, "meditation_room", "").contains("静坐到下月"), "bed_prompt", bed_prompt)
	_sm.get_state(SID)["dailies_done"] = []
	_dir.interact_facility(REGION, "meditation_room")
	check.call(_dq.is_dialogue_open and WudangSectVerify._all_pages(_dq).contains("2 件差事"), "resting_early_asks_first")
	_choose("先去办")
	_dq.close_dialogue()
	_gs.stamina = 5
	_dir.interact_facility("S05_wudang_dorm", "disciple_dorm")
	check.call(not _dq.is_dialogue_open and _sm.current_day == day0 + 2 and int(_gs.world_calendar["shichen_index"]) == 4 and _gs.stamina == _gs.max_stamina and _dq.toast_lbl.text.contains("睡了一夜") and _dir._dailies_left(SID) == 2, "bed_is_always_one_night", _dq.toast_lbl.text)
	var sst := _sm.get_state(SID)
	sst["confined_until"] = _sm.current_day + 2
	_dir.interact_facility("S05_wudang_dorm", "disciple_dorm")
	check.call(_sm.current_day == day0 + 2 and not _dq.is_dialogue_open and _dq.toast_lbl.text.contains("静室面壁"), "no_bed_while_confined", _dq.toast_lbl.text)
	sst["confined_until"] = 0
	var kept_status := str(sst["status"])
	sst["status"] = SectManager.STATUS_NONE
	_dir.interact_facility("S05_wudang_dorm", "disciple_dorm")
	check.call(_sm.current_day == day0 + 2 and not _dq.is_dialogue_open and _dq.toast_lbl.text.contains("外人"), "no_bed_for_visitors", _dq.toast_lbl.text)
	sst["status"] = kept_status
	router.travel_to("C01_luoyang_city", "from_east_road", true)
	check.call(hud.day_guide_label.text == "", "guide_silent_off_the_mountain")
	router.travel_to(REGION, "from_mountain_gate", true)

	# ---------- 5. 过场（用主场景里接好的那一份）：全黑时才换日，期间按键和存读档都不通
	var curtain: DayCurtain = main_node.get("day_curtain")
	var saves: SaveManager = main_node.get("save_manager")
	var pages: MenuPages = main_node.get("menu_pages")
	_dir.day_curtain = curtain.play
	var d1 := _sm.current_day
	_dir.rest_one_day(SID, true)
	var player: PlayerController = main_node.get("player")
	var held := _sm.current_day == d1 and player.controls_locked and curtain.is_playing()
	_dir.rest_one_day(SID, true) # 过场里再按一次不会多过一天
	var leaks := []
	var keys: Array[Key] = [KEY_ESCAPE, KEY_O, KEY_O, KEY_G, KEY_K, KEY_P, KEY_N, KEY_E]
	var pressed := 0
	for i in range(3000):
		if not curtain.is_playing():
			break
		if pressed < keys.size() * 3:
			_press(keys[pressed % keys.size()])
			pressed += 1
		if not player.controls_locked or saves.can_save() or pages.is_open or _dq.is_dialogue_open:
			leaks.append(pressed)
		await tree.process_frame
	check.call(pressed == keys.size() * 3 and leaks.is_empty(), "night_swallows_keys_and_blocks_saving", str(leaks))
	check.call(saves.can_save(), "saves_open_again_after_night")
	check.call(held and _sm.current_day == d1 + 28 and curtain._text.text.begins_with("忽焉一月") and not player.controls_locked and not curtain.visible, "night_curtain_changes_day_once", curtain.date_text())
	# 换日之前读了档：过场中止，读出来的那一天不会被推走
	var d2 := _sm.current_day
	_dir.rest_one_day(SID, true)
	await tree.process_frame
	curtain.abort()
	for i in range(120):
		await tree.process_frame
	check.call(_sm.current_day == d2 and not player.controls_locked and not curtain.visible, "aborted_night_never_changes_day")
	_dir.day_curtain = Callable()

	# ---------- 6. 十二个月不重样：同一件隔三个月以上才再来，每次换情景；七个月后到得了大典
	_fresh()
	_join()
	_sm.get_state(SID)["joined_day"] -= 1 # 入门头一夜已经过了，往后静坐一回就是一个月
	var last_month := {}
	var min_gap := 99
	var seen_scene := {}
	var repeat_scene := []
	var arc_day := 0
	var kinds := {}
	for month in range(1, 13):
		for id in _sm.dispatch_dailies(SID):
			kinds[id] = true
			if last_month.has(id):
				min_gap = mini(min_gap, month - int(last_month[id]))
			last_month[id] = month
			if _dir._dailies_left(SID) == 0: # 摆出来三件，办够两件剩下那件不用管
				continue
			var prompt := str(_dir.daily_scene(SID, id)["prompt"])
			if seen_scene.has(prompt):
				repeat_scene.append(prompt)
			seen_scene[prompt] = true
			_dir._finish_daily(SID, id, "best" if month % 2 == 1 else "ok")
		if arc_day == 0 and _sm.can_trigger_arc(SID)["ok"]:
			arc_day = month
		_dir.rest_one_day(SID, true)
	check.call(min_gap >= 4 and kinds.size() == 13, "duties_do_not_repeat_month_after_month", "最短隔 %d 个月，见到 %d 种" % [min_gap, kinds.size()])
	check.call(repeat_scene.is_empty() and seen_scene.size() == 24, "every_scene_is_new_for_twelve_months", str(repeat_scene))
	check.call(arc_day == 7, "arc_opens_after_seven_months", "第 %d 个月" % arc_day)

	# 一直留在外门（只有十一种可派）也一样
	_fresh()
	_join()
	_sm.get_state(SID)["joined_day"] -= 1
	last_month.clear()
	min_gap = 99
	seen_scene.clear()
	repeat_scene.clear()
	for month in range(1, 13):
		for id in _sm.dispatch_dailies(SID):
			if last_month.has(id):
				min_gap = mini(min_gap, month - int(last_month[id]))
			last_month[id] = month
			if _dir._dailies_left(SID) == 0: # 摆出来三件，办够两件剩下那件不用管
				continue
			var prompt := str(_dir.daily_scene(SID, id)["prompt"])
			if seen_scene.has(prompt):
				repeat_scene.append(prompt)
			seen_scene[prompt] = true
			_dir._finish_daily(SID, id, "ok")
			_sm.get_state(SID)["renown"] = 20.0
		_dir.rest_one_day(SID, true)
	check.call(_sm.get_rank(SID) == "outer" and min_gap >= 3 and repeat_scene.size() <= 1, "outer_disciple_duties_vary_too", "最短隔 %d 个月，重复情景 %d 个" % [min_gap, repeat_scene.size()])

	# ---------- 7. 每件差事在它该在的地方办得成（四位 NPC、两处设施）
	var stuck := []
	var hosts := {"gatekeeper": GATE, "master": MASTER, "enforcer": ENFORCER, "steward": STEWARD}
	for dd in s.dailies:
		_dir.rest_one_day(SID, true)
		_sm.dispatch_dailies(SID)
		_sm.get_state(SID)["dailies_today"] = [dd.daily_id]
		var cfg: Dictionary = _dir.content[SID]["dailies"][dd.daily_id]
		var opts: Array = _dir.daily_scene(SID, dd.daily_id)["options"]
		var idx := -1
		for i in range(opts.size()):
			if ["best", "battle"].has(str(opts[i]["grade"])) and idx < 0:
				idx = i
		if str(cfg.get("facility", "")) != "":
			_dir.interact_facility(REGION, str(cfg["facility"]))
		else:
			if _dir.provide_indicator(hosts[cfg["npc"]]) != "！":
				stuck.append(dd.daily_id + " 没有叹号")
			_dq.open_dialogue_for_npc(hosts[cfg["npc"]])
			_choose(dd.label)
		if cfg.has("field"): # 要实地走的由 --verify-wudang-time 管
			_dq.close_dialogue()
			continue
		_choose(str(opts[idx]["label"]))
		if opts[idx]["grade"] == "battle":
			await _frames(2)
			if not _in_battle(str(opts[idx]["encounter"])):
				stuck.append(dd.daily_id + " 没开打")
			await _leave_battle(true)
			if not WudangSectVerify._all_pages(_dq).contains(str(opts[idx]["win_line"]).substr(0, 8)):
				stuck.append(dd.daily_id + " 打完没话说")
		_dq.close_dialogue()
		if not (_sm.get_state(SID)["dailies_done"] as Array).has(dd.daily_id):
			stuck.append(dd.daily_id)
	check.call(stuck.is_empty(), "every_duty_can_be_done_in_place", str(stuck))
	# 输了：切磋照算完成，办差打输算办砸
	var spar_opt := {"win": "best", "lose": "ok", "lose_line": "输了。"}
	for row: Array in [["wd_taiji_sparring", spar_opt, true], ["wd_night_patrol", {"win": "best", "lose": "fail"}, false]]:
		_dir.rest_one_day(SID, true)
		_sm.dispatch_dailies(SID)
		_sm.get_state(SID)["dailies_today"] = [row[0]]
		_dir.start_duel("daily", SID, "wudang_spar_disciple", "", {"daily_id": row[0], "option": row[1], "speaker": "场边"})
		await _leave_battle(false)
		_dq.close_dialogue()
		check.call((_sm.get_state(SID)["dailies_done"] as Array).has(row[0]) == row[2] and _dir._daily_failed_today(SID, row[0]) != row[2], "losing_%s_counts_right" % row[0])

	# ---------- 8. 声望赏赐：到档能领、只领一次、犯门规停用
	_fresh()
	_join()
	check.call(_dir._claimable_gifts(SID, "steward").is_empty(), "no_gift_at_twenty")
	_sm.grant_renown(SID, 60)
	_sm.try_promote(SID)
	_sm.try_promote(SID)
	var mp0 := _gs.martial_points
	_dq.open_dialogue_for_npc(STEWARD)
	_choose("月例")
	_dq.close_dialogue()
	check.call(_gs.martial_points == mp0 + 30 and _dir._claimable_gifts(SID, "steward").is_empty(), "stipend_claimed_once")
	check.call(_dir._claimable_gifts(SID, "master").size() == 2, "master_teaches_at_sixty_and_eighty")
	var gsave := _dir.export_state()
	_dir.reset_story()
	_dir.import_state(JSON.parse_string(JSON.stringify(gsave)))
	check.call(_dir._claimable_gifts(SID, "steward").is_empty() and _dir._claimable_gifts(SID, "master").size() == 2, "claimed_gifts_survive_save")
	_sm.report_deed("bully_weak")
	check.call(_dir._claimable_gifts(SID, "master").is_empty() and _sm.get_renown(SID) == 70, "rule_break_costs_renown_and_teaching", "声望 %d" % _sm.get_renown(SID))
	check.call(hud.day_guide_label.text.contains("思过还剩一个月"), "guide_counts_confinement", hud.day_guide_label.text)

	# 出师以后也能回来领，头上的叹号领完就没
	_dir.reset_story()
	_dir.import_state(JSON.parse_string(JSON.stringify(gsave)))
	_sm.get_state(SID)["renown"] = 80.0
	_sm.get_state(SID)["suspensions"] = {}
	_sm.get_state(SID)["confined_until"] = 0
	_sm.get_state(SID)["status"] = SectManager.STATUS_GRADUATED
	var ms: MartialMeridianSystem = _dir.martial
	ms.reset_to_starter_state(false)
	_dir.get_story(SID)["insight"] = "none" # 那一夜坐过了，叹号只剩领传功这一桩
	var marked := _dir.provide_indicator(MASTER) == "！"
	var mp1 := _gs.martial_points
	for label in ["请掌教传功", "请掌教再传功"]:
		_dq.open_dialogue_for_npc(MASTER)
		_choose(label)
		_dq.close_dialogue()
	check.call(marked and _gs.martial_points == mp1 + 150 and _dir.provide_indicator(MASTER) != "！", "graduate_can_claim_from_master", "武学点 +%d" % (_gs.martial_points - mp1))
	check.call(_dir._claimable_gifts(SID, "master").is_empty(), "gifts_claimed_once")

	# ---------- 8b. 跟宋明远学剑：声望到了才教，点数不够不教，两仪剑要先破剑阵
	_fresh()
	_join()
	ms.reset_to_starter_state(false)
	_sm.get_state(SID)["renown"] = 10.0
	check.call(_dir._open_lessons(SID, "enforcer").map(func(l: Dictionary) -> String: return l["learn"]) == ["wudang_fist"], "only_fist_below_twenty")
	_sm.get_state(SID)["renown"] = 40.0
	_gs.set_martial_points(30)
	_dq.open_dialogue_for_npc(ENFORCER)
	_choose("请教武功")
	var greyed := _dq.active_dialogue_choices.filter(func(c: Dictionary) -> bool: return bool(c.get("disabled", false)))
	check.call(greyed.any(func(c: Dictionary) -> bool: return str(c["label"]).contains("流云剑") and str(c["hint"]) == "武学点还差 10"), "greyed_lesson_says_what_is_missing", str(greyed))
	_choose("流云剑")
	check.call(ms.get_skill_rank("liuyun_sword") == 0 and _gs.martial_points == 30, "lesson_needs_points")
	_dq.close_dialogue()
	_gs.set_martial_points(200)
	_dq.open_dialogue_for_npc(ENFORCER)
	_choose("请教武功")
	_choose("流云剑")
	WudangSectVerify._advance_to_choices(_dq)
	_choose("两仪剑")
	check.call(ms.equipped_in_slot(1) == "liuyun_sword" and ms.get_skill_rank("liangyi_sword") == 0 and _gs.martial_points == 160, "lesson_paid_and_array_first")
	# 两仪剑阵不用等差事派到，当场就能请人来摆；输了接着再来（试玩 19）
	WudangSectVerify._advance_to_choices(_dq)
	_choose("现在就摆阵")
	_dq.close_dialogue()
	await _frames(3)
	check.call(_in_battle("wudang_spar_array"), "array_on_call")
	await _leave_battle(false)
	WudangSectVerify._advance_to_choices(_dq)
	check.call(not ms.is_learned("liangyi_sword") and WudangSectVerify._find_choice(_dq, "再破一回") >= 0, "array_can_be_tried_again")
	_choose("再破一回")
	_dq.close_dialogue()
	await _frames(3)
	await _leave_battle(true)
	check.call(ms.is_learned("liangyi_sword") and WudangSectVerify._all_pages(_dq).contains("左手借了") and (_sm.get_state(SID)["dailies_done"] as Array).is_empty(), "array_win_teaches_and_he_comments", WudangSectVerify._all_pages(_dq))
	_dq.close_dialogue()
	check.call(not _dir._can_call_match(SID, _dir._lesson_of(SID, "liangyi_sword")), "array_only_until_learned")
	ms.learned_skill_ranks.erase("liangyi_sword")
	ms.equipped_skill_ids.erase("liangyi_sword")
	_dir.get_story(SID)["beaten"] = []
	for win: bool in [false, true]: # 打输不算破阵
		_dir.start_duel("daily", SID, "wudang_spar_array", "", {"daily_id": "wd_taiji_sparring", "option": {"win": "best", "lose": "ok"}, "speaker": "场边"})
		await _leave_battle(win)
		_dq.close_dialogue()
		check.call(_dir.get_story(SID)["beaten"] == (["wudang_spar_array"] if win else []), "array_%s_recorded" % ("win" if win else "loss"))
		check.call(ms.is_learned("liangyi_sword") == win, "array_teaches_liangyi_%s" % ("win" if win else "loss"))
	check.call(ms.equipped_in_slot(2) == "liangyi_sword", "liangyi_goes_straight_to_its_slot")
	# 早先破过阵、没花点学的旧存档：找宋明远白学
	ms.reset_to_starter_state(false)
	_gs.set_martial_points(0)
	_dir.import_state(JSON.parse_string(JSON.stringify(_dir.export_state())))
	check.call(bool(_dir.take_lesson(SID, "enforcer", "liangyi_sword")["ok"]) and _gs.martial_points == 0, "old_array_win_still_counts")
	# 出师前没破过阵的旧存档：不用再打；思过时不教
	ms.reset_to_starter_state(false)
	_dir.get_story(SID)["beaten"] = []
	_gs.set_martial_points(200)
	_sm.get_state(SID)["status"] = SectManager.STATUS_GRADUATED
	check.call(bool(_dir.take_lesson(SID, "enforcer", "liangyi_sword")["ok"]), "graduate_learns_without_array")
	_sm.get_state(SID)["status"] = SectManager.STATUS_MEMBER
	_sm.get_state(SID)["confined_until"] = _sm.current_day + 3
	check.call(_sm.is_confined(SID) and _dir._open_lessons(SID, "enforcer").is_empty(), "no_lessons_while_confined")
	_sm.get_state(SID)["confined_until"] = 0
	var hints_ok := true
	for l: Dictionary in _dir.content[SID]["lessons"]:
		if not ms.skills_by_id.has(l["learn"]) or bool(l.get("quiet", false)) or l.has("beat"): # 心法页不写去哪学；补学的和破阵的另有来路
			continue
		var hint: String = (ms.skills_by_id[l["learn"]] as SkillData).learn_hint
		hints_ok = hints_ok and hint.contains("声望到 %d" % int(l["at"])) and hint.contains("%d 武学点" % int(l["cost"]) if int(l["cost"]) > 0 else "不用武学点")
	check.call(hints_ok, "lesson_hints_match_data")

	# ---------- 8b2. 松鹤要人先理三回药材：提过要求之后天天能去找他理，任务栏写着第几回
	_fresh()
	_join()
	ms.reset_to_starter_state(false)
	_gs.set_flag("wudang_morning_sparring_habit", false)
	_sm.get_state(SID)["renown"] = 40.0
	_gs.set_martial_points(500)
	check.call(_dq.side_tasks().is_empty() and _dir._chore_choices(SID, "steward").is_empty(), "no_help_before_he_asks")
	_dq.open_dialogue_for_npc(STEWARD)
	_choose("请教武功")
	var asked_txt := WudangSectVerify._all_pages(_dq)
	var palm := _dir._lesson_choices(SID, "steward")
	check.call(asked_txt.contains("理三回药材") and palm.any(func(c: Dictionary) -> bool: return bool(c.get("disabled", false)) and str(c["hint"]) == "先理药材 0/3"), "steward_asks_for_help", str(palm))
	WudangSectVerify._advance_to_choices(_dq)
	_dq.speech.complete_text()
	var off := _dq.active_dialogue_choices.find_custom(func(c: Dictionary) -> bool: return bool(c.get("disabled", false)))
	check.call(off >= 0 and _dq.speech.is_choice_disabled(off) and not _dq.speech.is_choice_disabled(_dq.speech.choice_index) and not _dq.select_choice(off) and _dq.is_dialogue_open, "greyed_choice_cannot_be_picked")
	_dq.close_dialogue()
	check.call(_dq.side_tasks().any(func(t: Dictionary) -> bool: return str(t["title"]) == "理药材 0/3" and str(t["step"]).contains("松鹤")), "tracker_shows_herb_count", str(_dq.side_tasks()))
	for n in range(3):
		_sm.get_state(SID)["dailies_today"] = ["wd_spring_water"] # 今天没派到药材也能理
		_sm.get_state(SID)["dailies_done"] = []
		_sm.get_state(SID)["dispatch_day"] = _sm.current_day
		var silver0 := _gs.silver
		_dq.open_dialogue_for_npc(STEWARD)
		WudangSectVerify._advance_to_choices(_dq)
		_choose("理药材")
		WudangSectVerify._advance_to_choices(_dq)
		_dq.select_choice(0)
		var kept: Dictionary = JSON.parse_string(JSON.stringify(_dir.export_state()))
		_dir.import_state(kept)
		check.call(int(_dir.get_story(SID)["daily_seen"]["wd_herb_sorting"]) == n + 1 and _gs.silver == silver0 and not bool(_dir.resolve_chore(SID, "cotton_palm", 0)["ok"]), "herbs_once_a_day_%d" % (n + 1))
		_dq.close_dialogue()
		if n == 0: # 当天又正好派到理药材：赏钱照给，次数不多算
			_sm.get_state(SID)["dailies_today"] = ["wd_herb_sorting"]
			var dup := _dir._finish_daily(SID, "wd_herb_sorting", "best")
			check.call(bool(dup["ok"]) and int(_dir.get_story(SID)["daily_seen"]["wd_herb_sorting"]) == 1, "duty_after_help_counts_once", str(dup))
			_dir._to_morning_after(30)
			_sm.get_state(SID)["dailies_today"] = []
			var bad: Array = _dir.daily_scene(SID, "wd_herb_sorting")["options"]
			var worst := bad.find_custom(func(o: Dictionary) -> bool: return str(o["grade"]) == "fail")
			check.call(worst >= 0 and bool(_dir.resolve_chore(SID, "cotton_palm", worst)["ok"]) and int(_dir.get_story(SID)["daily_seen"]["wd_herb_sorting"]) == 1, "botched_help_does_not_count")
			_sm.get_state(SID)["dailies_today"] = ["wd_herb_sorting"]
			_sm.get_state(SID)["dailies_done"] = []
			_sm.get_state(SID)["dispatch_day"] = _sm.current_day
			var retry := _dir._finish_daily(SID, "wd_herb_sorting", "ok")
			check.call(bool(retry["ok"]) and int(_dir.get_story(SID)["daily_seen"]["wd_herb_sorting"]) == 2, "duty_after_botched_help_counts", str(retry))
			_dir.get_story(SID)["daily_seen"]["wd_herb_sorting"] = 1
		_dir._to_morning_after(30)
	check.call(_dq.side_tasks().any(func(t: Dictionary) -> bool: return str(t["title"]).contains("学绵掌")), "tracker_says_go_learn", str(_dq.side_tasks()))
	_dq.open_dialogue_for_npc(STEWARD)
	_choose("请教武功")
	WudangSectVerify._advance_to_choices(_dq)
	_choose("绵掌")
	check.call(ms.is_learned("cotton_palm") and WudangSectVerify._find_choice(_dq, "绵掌") < 0, "palm_learned_after_three_days")
	_dq.close_dialogue()
	check.call(_dq.side_tasks().is_empty(), "herb_task_goes_away", str(_dq.side_tasks()))
	# 师姐：先陪一次早课，当天就能去
	_dq.open_dialogue_for_npc(SENIOR)
	_choose("请教武功")
	WudangSectVerify._advance_to_choices(_dq)
	check.call(WudangSectVerify._find_choice(_dq, "陪师姐练早课") >= 0 and _dq.side_tasks().any(func(t: Dictionary) -> bool: return str(t["title"]) == "陪师姐练早课 0/1"), "senior_practice_offered", str(_dq.side_tasks()))
	(_main.get("world_router") as WorldRouter).travel_to("S05_wudang_mountain", "from_mountain", true)
	_dq.open_dialogue_for_npc(SENIOR)
	WudangSectVerify._advance_to_choices(_dq)
	var pav: CutscenePlayer = _main.get("cutscene_player")
	pav.auto_trigger = true
	_choose("陪师姐练早课")
	await _frames(3)
	var playing := pav.is_playing and pav.scene_id == "wd_pavilion" and not _dq.is_dialogue_open
	for i in range(400):
		if not pav.is_playing:
			break
		if pav._waiting == "choice":
			pav.choose(0)
		else:
			pav.skip()
		await _frames(1)
	pav.auto_trigger = false
	check.call(playing and not pav.is_playing and bool(_gs.get_flag("wudang_morning_sparring_habit", false)), "practice_plays_right_away")
	check.call(_dq.side_tasks().any(func(t: Dictionary) -> bool: return str(t["title"]).contains("学鹤云步")), "senior_practice_done", str(_dq.side_tasks()))

	# ---------- 8c. 沈青鸢教轻功：条件一条条试
	_fresh()
	_join()
	ms.reset_to_starter_state(false)
	_gs.set_martial_points(1000)
	_gs.set_flag("wudang_morning_sparring_habit", false)
	_gs.set_flag("cs_seen_wd_footprints", false)
	_sm.get_state(SID)["renown"] = 100.0
	var refused := true
	for l: Array in [["senior", "heyun_step"], ["senior", "tiyun_zong"], ["steward", "cotton_palm"], ["enforcer", "liangyi_sword"]]:
		var no := _dir.take_lesson(SID, l[0], l[1])
		refused = refused and not bool(no["ok"]) and str(no["pages"]) != "[]" and not ms.is_learned(l[1])
	check.call(refused and _gs.martial_points == 1000, "locked_lessons_say_why_and_cost_nothing")
	check.call(_dir._open_lessons(SID, "master").is_empty(), "master_keeps_story_arts_to_himself", str(_dir._open_lessons(SID, "master")))
	_gs.set_flag("wudang_morning_sparring_habit", true)
	_dq.open_dialogue_for_npc(SENIOR)
	_choose("请教武功")
	_choose("鹤云步")
	_dq.close_dialogue()
	check.call(ms.equipped_in_slot(4) == "heyun_step" and _gs.martial_points == 1000, "senior_teaches_heyun_step_for_free")
	# 走到松岭石壁前，自己看出门道；只演一次
	var cs: CutscenePlayer = _main.get("cutscene_player")
	var was_auto := cs.auto_trigger
	cs.auto_trigger = false
	router.travel_to("S05_wudang_wild", "from_yard", true)
	await _frames(3)
	var wall := Vector2(26.5, -13.5)
	_main.player.set_pose(Vector3(wall.x, WildGround.walk_height(wall), wall.y), 3, 0)
	check.call(WildGround.off_walk(wall) <= 0.5 and cs.check_triggers() and cs.scene_id == "wd_footprints", "footprints_scene_starts_at_wall", cs.scene_id)
	cs.skip()
	await _frames(3)
	check.call(not cs.is_playing and _gs.has_flag("cs_seen_wd_footprints") and not cs.check_triggers(), "footprints_seen_once")
	check.call(bool(_dir.take_lesson(SID, "senior", "tiyun_zong")["ok"]) and _gs.martial_points == 880, "footprints_open_tiyun_zong")
	# 早课以前就出师的旧存档：鹤云步直接教；石壁还是要自己去看。点数不够照样不教
	ms.reset_to_starter_state(false)
	_sm.get_state(SID)["status"] = SectManager.STATUS_GRADUATED
	_gs.set_flag("wudang_morning_sparring_habit", false)
	_gs.set_flag("cs_seen_wd_footprints", false)
	_gs.set_martial_points(119)
	_dq.open_dialogue_for_npc(SENIOR)
	_choose("请教武功")
	_choose("鹤云步")
	_dq.close_dialogue()
	var wall_first := bool(_dir.take_lesson(SID, "senior", "tiyun_zong")["ok"])
	check.call(ms.is_learned("heyun_step") and not wall_first and cs.conditions.test("sect:wudang:disciple"), "graduate_learns_heyun_step_and_sees_wall")
	_gs.set_flag("cs_seen_wd_footprints", true)
	check.call(not bool(_dir.take_lesson(SID, "senior", "tiyun_zong")["ok"]) and _gs.martial_points == 119, "tiyun_zong_needs_points")

	# ---------- 8d. 长拳一进门就教；绵掌先理药材
	_fresh()
	_join()
	ms.reset_to_starter_state(false)
	_gs.set_martial_points(1000)
	_sm.get_state(SID)["renown"] = 5.0
	_dq.open_dialogue_for_npc(ENFORCER)
	_choose("请教武功")
	_choose("武当长拳")
	_dq.close_dialogue()
	check.call(ms.equipped_in_slot(0) == "wudang_fist" and _gs.martial_points == 1000, "enforcer_teaches_fist_first")
	_sm.get_state(SID)["renown"] = 20.0
	for i in range(3):
		_dir._after_daily(SID, "wd_herb_sorting")
	_dir.import_state(JSON.parse_string(JSON.stringify(_dir.export_state())))
	check.call(bool(_dir.take_lesson(SID, "steward", "cotton_palm")["ok"]) and _gs.martial_points == 1000, "chores_open_cotton_palm_after_load")
	ms.reset_to_starter_state(false)
	_dir.get_story(SID)["daily_seen"] = {}
	_sm.get_state(SID)["status"] = SectManager.STATUS_GRADUATED
	check.call(bool(_dir.take_lesson(SID, "steward", "cotton_palm")["ok"]), "graduate_learns_palm_without_chores")

	# ---------- 8e. 老虎：外人打赢没用，门里人打赢悟出虎爪手；出师的人还能涨声望
	_fresh()
	ms.reset_to_starter_state(false)
	_dir.on_encounter_finished("houshan_tiger", true)
	var stranger := ms.is_learned("tiger_claw")
	_join()
	_dir.on_encounter_finished("houshan_tiger", false)
	check.call(not stranger and not ms.is_learned("tiger_claw"), "tiger_teaches_only_disciples_who_win")
	var before := _sm.get_renown(SID)
	_dir.on_encounter_finished("houshan_tiger", true)
	await _frames(3)
	check.call(ms.is_learned("tiger_claw") and _sm.get_renown(SID) == before and _dq.is_dialogue_open, "tiger_win_teaches_tiger_claw")
	_dq.close_dialogue()
	_sm.get_state(SID)["status"] = SectManager.STATUS_GRADUATED
	_dir.on_encounter_finished("houshan_tiger", true)
	check.call(_sm.get_renown(SID) == before + 2, "graduate_earns_renown_from_beasts", "%d → %d" % [before, _sm.get_renown(SID)])
	check.call(_dq.toast_lbl.text.contains("声望") or _dq._toast_queue.any(func(t: String) -> bool: return t.contains("声望涨了")), "beast_renown_is_told", "%s %s" % [_dq.toast_lbl.text, _dq._toast_queue])

	# ---------- 8f. 潭边木箱：外人不好动，巨蟒在就近不了身；绵掌五重才读得懂，读不懂先揣着
	_fresh()
	ms.reset_to_starter_state(false)
	_gs.global_flags.erase("daily_houshan_python_daily")
	router.travel_to("S05_wudang_wild", "from_yard", true)
	await _frames(3)
	var chest := router.active_region_node.find_child("WW_Chest", true, false) as Node3D
	var chest_open := router.active_region_node.find_child("WW_Chest_Open", true, false) as Node3D
	var by_chest := Vector2(1.0, -18.7)
	_main.player.set_pose(Vector3(by_chest.x, WildGround.walk_height(by_chest), by_chest.y), 3, 0)
	var near := _dq.get_nearest_interactable()
	check.call(WildGround.off_walk(by_chest) <= 0.0 and str(near.get("id", "")) == "cold_pool_chest" and str(near.get("prompt", "")) == "打开旧木箱" and chest.visible and not chest_open.visible, "chest_in_reach", str(near))
	_dir.interact_facility("S05_wudang_wild", "cold_pool_chest")
	_join()
	_dir.interact_facility("S05_wudang_wild", "cold_pool_chest")
	check.call((_dir.get_story(SID)["chests"] as Array).is_empty() and not _gs.inventory_items.has("半本铁掌谱"), "python_and_strangers_keep_chest_shut")
	_gs.record_daily_usage("houshan_python_daily")
	_dq.try_interact_nearby(true)
	_dq.close_dialogue()
	check.call(_gs.inventory_items.has("半本铁掌谱") and not ms.is_learned("iron_palm") and chest_open.visible and not chest.visible and _dq.get_nearest_interactable().get("id", "") != "cold_pool_chest", "chest_opens_once")
	_dir.import_state(JSON.parse_string(JSON.stringify(_dir.export_state())))
	router.travel_to("S05_wudang_mountain", "from_wild", true)
	await _frames(2)
	router.travel_to("S05_wudang_wild", "from_yard", true)
	await _frames(3)
	check.call((router.active_region_node.find_child("WW_Chest_Open", true, false) as Node3D).visible, "chest_stays_open_after_load")
	ms.learn("cotton_palm")
	ms.learned_skill_ranks["cotton_palm"] = 4
	ms.growth_changed.emit()
	await _frames(2)
	var read_early := ms.is_learned("iron_palm")
	_dq.clear_toast() # 前一条「巨蟒守着」还亮着，新的会排在后面
	ms.learned_skill_ranks["cotton_palm"] = 5
	ms.growth_changed.emit()
	await _frames(2)
	check.call(not read_early and ms.equipped_in_slot(2) == "iron_palm", "cotton_five_unlocks_manual")
	check.call(_dq.toast_panel.visible and _dq.toast_lbl.text.contains("震山铁掌") and _dq.toast_panel.get_canvas_layer_node().layer > (_main.get("menu_pages") as MenuPages).ui_layer.layer, "manual_toast_shows_over_martial_page", _dq.toast_lbl.text)
	pages.open("martial")
	var stale := _dq.toast_panel.visible
	_dq.show_toast("页面里新弹的")
	check.call(pages.is_open and not stale and _dq.toast_panel.is_visible_in_tree(), "page_drops_old_toast_keeps_new")
	pages.close()
	# 开箱时绵掌已经五重：当场读懂
	(_dir.get_story(SID)["chests"] as Array).clear()
	_gs.inventory_items.erase("半本铁掌谱")
	ms.reset_to_starter_state(false)
	ms.learn("cotton_palm")
	ms.learned_skill_ranks["cotton_palm"] = 5
	_dir.interact_facility("S05_wudang_wild", "cold_pool_chest")
	_dq.close_dialogue()
	check.call(ms.is_learned("iron_palm") and _gs.inventory_items.has("半本铁掌谱"), "ready_reader_learns_at_chest")

	# ---------- 8g. 学武功的小演出：师父打一手、主角跟一手；能跳过，跳过也学会；没师父的自己打
	_dq.clear_toast()
	var arts: Array = (_dir.content[SID]["lessons"] as Array).map(func(l: Dictionary) -> String: return str(l["learn"])) + ["tiger_claw", "iron_palm"]
	check.call(arts.all(ArtShow.has_show), "every_taught_art_has_a_show", str(arts))
	_fresh()
	_join()
	ms.reset_to_starter_state(false)
	_gs.set_martial_points(1000)
	_gs.set_flag("wudang_morning_sparring_habit", true)
	_gs.set_flag("cs_seen_wd_footprints", true)
	_sm.get_state(SID)["renown"] = 100.0
	router.travel_to(REGION, "from_mountain_gate", true)
	await _frames(3)
	_dir.sync_world()
	cs.auto_trigger = true
	for skipped: bool in [false, true]:
		var art := "heyun_step" if not skipped else "tiyun_zong"
		if not skipped:
			_dq.open_dialogue_for_npc(SENIOR)
			_choose("请教武功")
		var points := _gs.martial_points
		_choose("鹤云步" if not skipped else "梯云纵")
		var paid := points - _gs.martial_points
		var learned_first := ms.is_learned(art) and not cs.is_playing
		_dq.close_dialogue()
		await _frames(3)
		var staged := cs.is_playing and cs.actors.has("master") and cs.actors.has("hero")
		var performers := {}
		if skipped:
			cs.skip()
		else:
			Engine.time_scale = 4.0
			var t0 := Time.get_ticks_msec()
			while cs.is_playing and Time.get_ticks_msec() - t0 < 15000:
				for id: String in cs.actors:
					if (cs.actors[id] as CutsceneActor).pose == "art":
						performers[id] = true
				await tree.process_frame
			Engine.time_scale = 1.0
		await _frames(4)
		check.call(learned_first and staged and not cs.is_playing and (skipped or performers.size() == 2), "lesson_show_%s" % ("skipped" if skipped else "plays_master_then_hero"), "%s %s" % [art, performers.keys()])
		check.call(paid == (120 if skipped else 0) and points - _gs.martial_points == paid, "lesson_show_charges_once_%s" % art, str(paid))
		check.call(_dq.toast_lbl.text.contains(ms.display_name_of(art)), "lesson_show_toast_%s" % art, _dq.toast_lbl.text)
		if not skipped:
			var said := WudangSectVerify._all_pages(_dq)
			check.call(_dq.is_dialogue_open and said.contains("鸭子") and said.contains("摔了不许哭"), "teacher_comments_then_asks_again", said)
	_dq.close_dialogue()
	await _frames(3)
	check.call(not _main.player.controls_locked and not cs.is_playing and not cs.scenes.has(CutscenePlayer.ONCE_ID), "controls_back_after_lesson")
	# 木箱里的谱子：只有主角一个人打
	(_dir.get_story(SID)["chests"] as Array).clear()
	_gs.inventory_items.erase("半本铁掌谱")
	_gs.record_daily_usage("houshan_python_daily")
	ms.learn("cotton_palm")
	ms.learned_skill_ranks["cotton_palm"] = 5
	cs.auto_trigger = false
	router.travel_to("S05_wudang_wild", "from_yard", true)
	await _frames(3)
	_main.player.set_pose(Vector3(by_chest.x, WildGround.walk_height(by_chest), by_chest.y), 3, 0)
	cs.auto_trigger = true
	_dir.interact_facility("S05_wudang_wild", "cold_pool_chest")
	_dq.close_dialogue()
	await _frames(3)
	check.call(ms.is_learned("iron_palm") and cs.is_playing and cs.actors.keys() == ["hero"], "manual_show_is_solo", str(cs.actors.keys()))
	cs.skip()
	await _frames(3)
	check.call(not cs.is_playing and not _main.player.controls_locked, "manual_show_ends")
	# 室内：清虚身边有香炉，演完主角不能卡在里面；点数只扣一次
	var room_ok := []
	for room: Array in [[MASTER, "taiji_fist"], [ENFORCER, "wudang_fist"], [STEWARD, "cotton_palm"]]:
		cs.auto_trigger = false
		var home: Dictionary = _dq.npcs_by_id[room[0]]
		router.travel_to(str(home["region_id"]), "default", true)
		await _frames(3)
		_dir.sync_world()
		await tree.physics_frame
		await tree.physics_frame
		cs.auto_trigger = true
		var npc_at := Vector3.INF
		for e: Dictionary in _dq.active_npc_entries:
			if e["npc_id"] == room[0]:
				npc_at = (e["node"] as Node3D).position
		_main.player.set_pose(npc_at + Vector3(0.0, 0.0, 1.2), 3, 0)
		var began := ArtLesson.play(cs, _main.player, _dq, room[0], room[1], "")
		var spots := [_main.player.position]
		if began:
			for m: String in ["stage", "hero_at", "master_at"]:
				var xz: Array = cs.casts[CutscenePlayer.ONCE_ID]["marks"][m]
				spots.append(Vector3(xz[0], npc_at.y, xz[1]))
			cs.skip()
		await _frames(3)
		spots.append(_main.player.position)
		if not began or spots.slice(1).any(func(q: Vector3) -> bool: return not saves.can_stand_at(q)):
			room_ok.append([room[0], began, npc_at, spots])
	check.call(room_ok.is_empty(), "lesson_spots_stay_clear_of_furniture", str(room_ok))
	# 演不成：照旧弹提示；正忙着别的，师父不抢话
	ms.reset_to_starter_state(false)
	router.travel_to(REGION, "from_mountain_gate", true)
	await _frames(3)
	_dir.sync_world()
	var gain := {"npc": SENIOR, "sid": SID, "art": "heyun_step", "gain": "学会了「鹤云步」"}
	_gs.set_flag("wudang_morning_sparring_habit", true)
	_dq.clear_toast()
	cs.auto_trigger = false
	_main.player.controls_locked = true
	_dir._play_lesson(gain)
	await _frames(2)
	var quiet := not _dq.is_dialogue_open
	_main.player.controls_locked = false
	check.call(quiet and _dq.toast_lbl.text.contains("鹤云步"), "busy_lesson_falls_back_to_toast_only", _dq.toast_lbl.text)
	_dir._play_lesson(gain)
	await _frames(2)
	check.call(_dq.is_dialogue_open, "failed_show_still_asks_again")
	_dq.close_dialogue()
	# 演到一半换地图：收干净，学会了还是要说
	cs.auto_trigger = true
	_dq.clear_toast()
	var drill := router.active_region_node.find_children("WT_Drill_*", "MeshInstance3D", true, false)
	var shown := func() -> int: return drill.filter(func(n: Node) -> bool: return (n as Node3D).visible).size()
	var drill_seen: Array[int] = [shown.call()] # 练剑的弟子会挡镜头：演时让开，跳过、打断都要回来
	_dir._play_lesson(gain)
	await _frames(3)
	drill_seen.append(shown.call())
	cs.skip()
	await _frames(3)
	drill_seen.append(shown.call())
	_dq.close_dialogue()
	_dq.clear_toast()
	_dir._play_lesson(gain)
	await _frames(3)
	drill_seen.append(shown.call())
	var mid := cs.is_playing
	cs.abort()
	await _frames(2)
	drill_seen.append(shown.call())
	check.call(drill_seen == ([12, 0, 12, 0, 12] as Array[int]), "drill_makes_way_for_lesson", str(drill_seen))
	check.call(mid and not cs.is_playing and not _main.player.controls_locked and not cs.scenes.has(CutscenePlayer.ONCE_ID) and _dq.toast_lbl.text.contains("鹤云步"), "aborted_lesson_cleans_up_and_tells")
	# 话没说完就读档：旧的演出不留
	_dir._lesson_show = gain
	_dir._clear_runtime()
	check.call(_dir._lesson_show.is_empty(), "load_drops_pending_lesson")
	cs.auto_trigger = was_auto
	_dq.close_dialogue()

	# ---------- 8h. 主线送：登册传太极拳，大典了结传太极剑；旧存档大典办过了的，找掌教补学
	_fresh()
	_join()
	ms.reset_to_starter_state(false)
	_gs.set_flag("wudang_morning_sparring_habit", true)
	_sm.grant_renown(SID, 60)
	WudangSectVerify._old_hand(_sm)
	_sm.try_promote(SID)
	_dir.start_arc(SID)
	check.call(ms.equipped_in_slot(3) == "taiji_fist" and not ms.is_learned("taiji_sword"), "signing_up_brings_taiji_fist")
	_dir.get_story(SID)["arc_stage"] = SectStoryDirector.ARC_VERDICT
	_dir.resolve_verdict(SID, "wrong")
	check.call(ms.is_learned("taiji_sword"), "ceremony_brings_taiji_sword_even_if_lost")
	ms.reset_to_starter_state(false)
	check.call(bool(_dir.take_lesson(SID, "master", "taiji_fist")["ok"]) and bool(_dir.take_lesson(SID, "master", "taiji_sword")["ok"]), "old_save_catches_up_with_master")

	# ---------- 8h. 出师后观摩一夜：练剑多悟剑，练拳掌内功多悟太极功，只有一次；没悟到的声望 100 再请教
	check.call(_dir.keep_vigil(SID) == "", "no_vigil_before_graduation")
	for row: Array in [["taiyi_sword", 6, "sword", "zhenwu_sword", "art_wudang_taiji"], ["cotton_palm", 6, "fist", "art_wudang_taiji", "zhenwu_sword"]]:
		ms.reset_to_starter_state(false)
		ms.learn(row[0])
		ms.learned_skill_ranks[row[0]] = row[1]
		_sm.get_state(SID)["status"] = SectManager.STATUS_GRADUATED
		_sm.get_state(SID)["renown"] = 99.0
		_dir.get_story(SID)["insight"] = ""
		_dq.open_dialogue_for_npc("npc_wudang_qingxu")
		var offered := WudangSectVerify._find_choice(_dq, "观摩一夜") >= 0
		_dq.close_dialogue()
		var day := _sm.current_day
		var side := _dir.keep_vigil(SID)
		check.call(offered and side == row[2] and ms.is_learned(row[3]) and not ms.is_learned(row[4]) and _sm.current_day == day + 1, "vigil_%s" % row[2], side)
		_dir.import_state(JSON.parse_string(JSON.stringify(_dir.export_state())))
		check.call(_dir.keep_vigil(SID) == "" and _dir._open_lessons(SID, "master").all(func(l: Dictionary) -> bool: return l["learn"] != row[4]), "vigil_%s_once_and_waits_for_renown" % row[2])
		_sm.get_state(SID)["renown"] = 100.0
		check.call(bool(_dir.take_lesson(SID, "master", row[4])["ok"]) and ms.is_learned(row[4]), "vigil_%s_other_art_at_100" % row[2])
	ms.learn("taiyi_sword")
	_dir.get_story(SID)["insight"] = ""
	check.call(_dir.keep_vigil(SID) == "none", "vigil_with_both_known")
	# 什么都没练过算剑；悟到的那门已经会了，就悟另一门。没坐之前掌教头上有叹号
	_sm.get_state(SID)["renown"] = 0.0 # 没有赏赐可领，叹号只能是为了这一夜
	for row: Array in [["", "sword", "zhenwu_sword"], ["zhenwu_sword", "fist", "art_wudang_taiji"]]:
		ms.reset_to_starter_state(false)
		if row[0] != "":
			ms.learn(row[0])
		_dir.get_story(SID)["insight"] = ""
		var owed := _dir.provide_indicator("npc_wudang_qingxu")
		check.call(owed == "！" and _dir.keep_vigil(SID) == row[1] and ms.is_learned(row[2]) and _dir.provide_indicator("npc_wudang_qingxu") != "！", "vigil_falls_to_%s" % row[1], owed)
	# 大典办砸了：打野兽也只能涨到封顶，没悟到的那门学不到
	_sm.get_state(SID)["fortune"] = SectManager.FORTUNE_DECLINE
	_sm.get_state(SID)["renown"] = 59.0
	for _i in range(3):
		_dir.on_encounter_finished("houshan_tiger", true)
		_dq.close_dialogue()
	ms.reset_to_starter_state(false)
	check.call(_sm.get_renown(SID) == 60 and not bool(_dir.take_lesson(SID, "master", "zhenwu_sword")["ok"]), "decline_caps_renown_and_last_art", str(_sm.get_renown(SID)))
	cs.auto_trigger = was_auto

	_dir.import_state({"schema_version": 1, "clock": SectStoryDirector.STORY_CLOCK, "story": {SID: {"asked": ["cotton_palm", "cotton_palm", 3, "没有这门"], "chore_day": {"wd_herb_sorting": 4.0, "x": []}, "chore_ok_day": "坏的"}}})
	var ds := _dir.get_story(SID)
	check.call(ds["asked"] == ["cotton_palm"] and int(ds["chore_day"]["wd_herb_sorting"]) == 4 and int(ds["chore_day"]["x"]) == -1 and ds["chore_ok_day"] == {}, "dirty_chore_fields_sanitized", str(ds["chore_day"]))

	# ---------- 9. 旧存档（门忠、支持度分开记）换算成声望
	var old := {"schema_version": 1, "current_day": 9, "states": {SID: {"status": "member", "rank": "inner", "trial_passed": true,
		"loyalty": 34, "support": 66.5, "fortune": "neutral", "dispatch_day": 9, "dailies_today": ["wd_alchemy_watch", "wd_taiji_sparring"], "dailies_done": ["wd_alchemy_watch"]},
		"tangmen": {"status": "betrayed", "loyalty": 0, "support": 45.0, "hunted": true}}}
	var ok_old := _sm.import_state(JSON.parse_string(JSON.stringify(old)))
	check.call(ok_old and _sm.get_renown(SID) == 66 and _sm.get_rank(SID) == "inner" and _sm.can_trigger_arc(SID)["ok"], "old_save_keeps_unlocks", "声望 %d" % _sm.get_renown(SID))
	check.call(_sm.get_renown("tangmen") == 0 and bool(_sm.get_state("tangmen")["hunted"]) and not _sm.get_state(SID).has("loyalty"), "old_traitor_has_no_renown")
	_dir.import_state({"schema_version": 1, "story": {SID: {"trial_questions_passed": true, "arc_stage": 0, "daily_failed": {}}}})
	check.call(int(_sm.export_state()["schema_version"]) == SectManager.SAVE_SCHEMA and _sm.try_promote(SID) and _sm.get_rank(SID) == "true_disciple", "old_save_moves_on_with_renown_alone")
	check.call((_sm.get_state(SID)["dailies_recent"] as Array) == ["wd_alchemy_watch", "wd_taiji_sparring"], "old_save_remembers_todays_duties")
	check.call(_dir._claimable_gifts(SID, "steward").size() == 1, "old_save_can_collect_past_gifts")
	var junk := _dir.import_state({"schema_version": 1, "story": {SID: {"gifts_claimed": [40, 40, "x", null, -5], "daily_seen": {"wd_gate_duty": -3, "wd_spring_water": "2"}, "trial_questions_passed": [], "beaten": ["wudang_spar_array", "wudang_spar_array", 3, null], "chests": ["cold_pool_chest", "cold_pool_chest", "没有的箱子", 7], "insight": "both"}}})
	var js := _dir.get_story(SID)
	check.call(junk and js["gifts_claimed"] == [40] and js["daily_seen"] == {"wd_gate_duty": 0, "wd_spring_water": 2} and js["trial_questions_passed"] == false and js["beaten"] == ["wudang_spar_array"] and js["chests"] == ["cold_pool_chest"] and js["insight"] == "", "dirty_play_fields_sanitized", str(js["gifts_claimed"]))

	# ---------- 10. 出师：三问 → 和掌教过招，输了隔天直接再打
	_fresh()
	_join()
	_sm.grant_renown(SID, 60)
	_sm.try_promote(SID)
	_sm.try_promote(SID)
	WudangSectVerify._old_hand(_sm)
	_sm.start_arc(SID)
	_sm.resolve_arc(SID, SectManager.FORTUNE_PROSPER)
	# 从大殿里开打，输赢都要回到殿里原处，灯光也要恢复
	router.travel_to("S05_wudang_hall", "from_yard", true)
	await _frames(3)
	var duel_spot := Vector3(1.6, 0.0, -0.6)
	player.set_pose(duel_spot, 3, 0)
	var env: Environment = _main.get("world_env").environment
	var hall_ambient := env.ambient_light_energy
	_main.set("cam_orbit_offset", Vector2(1.2, 0.6)) # 右键拖开过的镜头，战后也要还在原处
	_dq.open_dialogue_for_npc(MASTER)
	_choose("出师")
	for best in [0, 1, 0]:
		WudangSectVerify._pick(_dq, best)
	_choose("赐招")
	await _frames(2)
	check.call(_in_battle(GRAD) and _bm.dummies[0].unit_name == "清虚道长", "graduation_is_a_fight_with_master")
	await _leave_battle(false)
	check.call(_sm.is_member(SID) and WudangSectVerify._all_pages(_dq).contains("下个月再来"), "graduation_loss_waits_a_day", WudangSectVerify._all_pages(_dq))
	var calm: Dictionary = _main.call("follow_pose_at", 0, duel_spot)
	check.call((_main.get("_saved_explore_cam_pos") as Vector3).is_equal_approx((calm["pos"] as Vector3) + Vector3(1.2, 0.6, 0.0)), "duel_from_talk_saves_the_calm_camera", str(_main.get("_saved_explore_cam_pos")))
	_main.set("cam_orbit_offset", Vector2.ZERO)
	check.call(_back_in_hall(router, player, duel_spot, env, hall_ambient), "lost_duel_returns_to_the_hall", "%s %s %.2f/%.2f" % [router.current_region_id, player.position, env.ambient_light_energy, hall_ambient])
	_dq.close_dialogue()
	for tale: Dictionary in _dir.content[SID]["side_stories"]: # 支线的夜戏会在睡前演，这里只看出师，归 wudang-side 查
		(_dir.get_story(SID)["side"] as Dictionary)[tale["id"]] = {"step": (tale["steps"] as Array).size(), "done": []}
	_dir.rest_one_day(SID, true)
	_dq.open_dialogue_for_npc(MASTER)
	_choose("出师")
	check.call(WudangSectVerify._find_choice(_dq, "赐招") >= 0, "graduation_retry_skips_questions")
	_choose("赐招")
	await _frames(2)
	await _leave_battle(true)
	_dq.close_dialogue()
	check.call(_sm.get_state(SID)["status"] == SectManager.STATUS_GRADUATED, "beating_master_graduates")
	check.call(_back_in_hall(router, player, duel_spot, env, hall_ambient), "won_duel_returns_to_the_hall", "%s %s %.2f/%.2f" % [router.current_region_id, player.position, env.ambient_light_energy, hall_ambient])
	router.travel_to(REGION, "from_mountain_gate", true)
	await _frames(3)
	# 真实的退场墨幕：战后的话等墨幕拉完才说，马上点「再来」一定能开打
	_fresh()
	_dir.get_story(SID)["trial_questions_passed"] = true
	_dir.start_duel("trial", SID, TRIAL, SENIOR)
	await _frames(2)
	_main.call("_on_battle_exit_requested")
	var early := false
	for i in range(600):
		await tree.process_frame
		early = early or (_dq.is_dialogue_open and bool(_main.call("is_battle_transition_locked")))
		_press(KEY_G) # 等的时候按键开不出面板
		early = early or pages.is_open
		if _dq.is_dialogue_open:
			break
	_choose("再来")
	await _frames(2)
	check.call(not early and _in_battle(TRIAL), "retry_right_after_curtain_works", "early=%s panel=%s in=%s dlg=%s" % [early, pages.is_open, _in_battle(TRIAL), _dq.is_dialogue_open])
	# 前两招不留手，倒下就算输
	_bm.set_simulation_frozen(true)
	_bm.set_combat_rng_override(0.99)
	_bm.hero.hp = 1
	await _bm._execute_bandit_turn(_bm.dummies[0], true)
	_bm.set_combat_rng_override(-1.0)
	check.call(_bm.phase == BattleManager.Phase.DEFEAT, "falling_to_the_first_move_is_a_loss")
	await _leave_battle(false)
	_dq.close_dialogue()
	# 等墨幕时重置了进度：旧的战后对话作废，操作还给玩家
	_dir.start_duel("trial", SID, TRIAL, SENIOR)
	await _frames(2)
	_main.call("_on_battle_exit_requested")
	for i in range(600):
		await tree.process_frame
		if not bool(_main.get("in_battle_mode")):
			break
	var waiting := bool(_main.call("is_battle_transition_locked"))
	_dir.reset_story()
	for i in range(600):
		await tree.process_frame
		if not bool(_main.call("is_battle_transition_locked")):
			break
	await _frames(3)
	check.call(waiting and not _dq.is_dialogue_open and not player.controls_locked, "reset_drops_waiting_dialogue")
	# 打到一半读别的档，旧战果不能写进新档
	_dir._pending_duel = {"kind": "trial", "sid": SID, "encounter": TRIAL, "npc": SENIOR}
	_dir.import_state(gsave)
	_fresh()
	_dir.on_encounter_finished(TRIAL, true)
	check.call(not _passed(), "loading_drops_pending_duel")

	# ---------- 11. 数值：走到哪一步就用哪一步的本事，自动出招模拟
	for enc in SIMS.keys():
		var row: Array = SIMS[enc]
		_kit(str(row[0]))
		var wins := 0
		var hp_left := 0
		var rounds := 0
		var saw_all := 0
		for i in range(SIM_FIGHTS):
			_enter(enc)
			NewbieVerify._shuffle_opening(2000 + i)
			if NewbieVerify._simulate():
				wins += 1
				hp_left += _bm.hero.hp * 100 / _bm.hero.max_hp
			rounds += _bm.round_number
			saw_all += 1 if _bm.dummies[0].script_done() else 0
			_leave()
		var left := hp_left / maxi(1, wins)
		if enc == TRIAL: # 师姐提前认输，就看不到梯云纵和太极剑了
			check.call(saw_all >= 18, "newbie_sees_the_last_move", "%d/%d" % [saw_all, SIM_FIGHTS])
		check.call(wins >= int(row[1]) and left <= int(row[2]), "balance_" + str(enc), "%s：%d/%d 胜，赢的平均剩 %d%% 气血，平均 %d 回合" % [row[0], wins, SIM_FIGHTS, left, rounds / SIM_FIGHTS])

	_fresh()
	var total := int(stats["passed"]) + failures.size()
	if failures.is_empty():
		print("[WDPLAY_VERIFY_PASS] All %d wudang play checks passed!" % total)
		tree.quit(0)
	else:
		print("[WDPLAY_VERIFY_FAIL] %d/%d failed: %s" % [failures.size(), total, str(failures)])
		tree.quit(1)


## 各阶段大概有的本事：newbie 刚出新手村；outer 刚拜师；inner 花掉两三天的武学点；graduate 打完大典
static func _kit(stage: String) -> void:
	_ms.reset_to_starter_state()
	(_main.get("newbie_village") as NewbieVillage).grant_basics()
	if stage == "newbie":
		return
	_ms.learn_internal_art("art_wudang_chunyang")
	_ms.set_primary_internal("art_wudang_chunyang")
	var ups := {"outer": 0, "inner": 2, "graduate": 4}[stage] as int
	for i in range(ups):
		_gs.set_martial_points(2000)
		_ms.upgrade_internal_art("art_wudang_chunyang")
		_ms.upgrade_skill("basic_thrust")
	_gs.set_martial_points(0)
	# 手里的经脉点也点上：升内门 30，办完大典、观摩祖师像再各 40，冲阳脉头一个大穴
	_ms.bonus_meridian_points = {"outer": 0, "inner": 30, "graduate": 110}[stage] as int
	MeridianVerify.open_path(_ms, "yang", 4)


static func _bind(main_node: Node) -> void:
	_main = main_node
	_dir = main_node.get("sect_story_director")
	_sm = main_node.get("sect_manager")
	_dq = main_node.get("dialogue_quest_manager")
	_bm = main_node.get("battle_manager")
	_gs = main_node.get("game_state")
	_ms = main_node.get("martial_meridian_system")
	NewbieVerify._bind(main_node)


static func _fresh() -> void:
	WudangSectVerify._fresh_start(_gs, _sm, _dir, _ms)
	_dir.refresh_day_guide()


static func _join() -> void:
	_gs.set_morality(15)
	_sm.pass_trial(SID)
	_sm.join_sect(SID)


static func _press(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = true
	_main.get_viewport().push_input(ev)


static func _passed() -> bool:
	return bool(_sm.get_state(SID)["trial_passed"])


static func _choose(sub: String) -> void:
	WudangSectVerify._pick(_dq, WudangSectVerify._find_choice(_dq, sub))


static func _frames(n: int) -> void:
	for i in range(n):
		await _main.get_tree().process_frame


static func _in_battle(enc: String) -> bool:
	return bool(_main.get("in_battle_mode")) and _bm.current_encounter == enc


static func _back_in_hall(router: WorldRouter, player: PlayerController, spot: Vector3, env: Environment, ambient: float) -> bool:
	return router.current_region_id == "S05_wudang_hall" and router.active_region_node.visible and player.position.distance_to(spot) < 0.05 \
			and absf(env.ambient_light_energy - ambient) < 0.05


static func _leave_battle(win: bool) -> void:
	await WudangSectVerify._finish_battle(_main, _bm, win)


static func _enter(enc: String) -> void:
	NewbieVerify._enter(enc)


static func _leave() -> void:
	NewbieVerify._leave()


## 实机截图：--capture-wudang-play=<png>,<guide|duty|trial|spar|array|thief|grad|panel|night>
static func capture(main_node: Node, out_path: String, view: String) -> void:
	_bind(main_node)
	var tree := main_node.get_tree()
	var router: WorldRouter = main_node.get("world_router")
	var player: PlayerController = main_node.get("player")
	router.travel_to(REGION, "from_mountain_gate", true)
	_fresh()
	_kit("outer")
	_join()
	_gs.world_calendar["shichen_index"] = 4
	_sm.dispatch_dailies(SID)
	_sm.get_state(SID)["dailies_today"] = ["wd_gate_duty", "wd_taiji_sparring"]
	_dir.refresh_day_guide()
	player.set_pose(Vector3(-1.2, 0.05, 4.2), 3, 0)
	var battles := {"trial": TRIAL, "spar": "wudang_spar_song", "array": "wudang_spar_array", "thief": "wudang_night_thief", "grad": GRAD}
	if battles.has(view):
		_main.call("request_encounter_battle", battles[view], true)
		await _frames(4)
		_bm.set_simulation_frozen(true)
		if view == "grad":
			_bm.dummies[0].set_grid_cell(_bm.hero.grid_cell + Vector2i(2, 0), true)
		if view != "thief":
			_bm.dummies[0].set_sheet("combat")
			_bm.dummies[0].set_frame(2 if view == "grad" else 0)
		if _bm.phase != BattleManager.Phase.PLAYER_TURN:
			_bm._begin_hero_turn()
		_bm.select_skill(0)
	elif view == "duty":
		router.travel_to("S05_wudang_mountain", "from_mountain", true)
		await _frames(4)
		player.set_pose(Vector3(2.2, -6.74, 43.4), 2, 0)
		_dq.open_dialogue_for_npc(GATE)
		_choose("山门知客")
	elif view in ["lesson", "tracker", "toast", "names", "chore"]:
		_sm.get_state(SID)["renown"] = 40.0
		_ms.reset_to_starter_state(false)
		_gs.set_martial_points(90)
		_gs.set_flag("wudang_morning_sparring_habit", false)
		_dq.world_sects_marked = true
		if view == "names":
			player.set_pose(Vector3(1.2, 0.05, 5.4), 3, 0)
		else:
			router.travel_to("S05_wudang_alchemy", "default", true)
			await _frames(4)
			_dq.open_dialogue_for_npc(STEWARD)
			_choose("请教武功")
			WudangSectVerify._advance_to_choices(_dq)
			if view != "lesson":
				_dq.close_dialogue()
			if view == "chore":
				_dq.open_dialogue_for_npc(STEWARD)
			_dq.speech.complete_text()
	elif view == "moves":
		_ms.reset_to_starter_state(false)
		_ms.learn("art_tuna_basic")
		_ms.learn("qi_channel")
		_ms.learn("basic_thrust")
		var mp := main_node.get("menu_pages") as MenuPages
		mp.open("martial")
		mp.martial_page.set_tab(1)
		mp.martial_page.pick_slot(5)
	elif view == "breath":
		_ms.reset_to_starter_state(false)
		_ms.learn("art_tuna_basic")
		_ms.learn("qi_channel")
		_main.call("request_encounter_battle", "wudang_spar_disciple", true)
		await _frames(4)
		if _bm.phase != BattleManager.Phase.PLAYER_TURN:
			_bm._begin_hero_turn()
		_bm.execute_hero_skill(5, _bm.hero.grid_cell, Vector2i.ZERO)
		await tree.create_timer(0.75).timeout
		main_node.call("_save_screenshot", out_path)
		tree.quit(0)
		return
	elif view == "panel":
		_dir._finish_daily(SID, "wd_gate_duty", "best")
		(main_node.get("menu_pages") as MenuPages).open("sect")
	elif view == "night":
		var curtain := DayCurtain.new()
		main_node.add_child(curtain)
		curtain.setup(player, _gs, Callable())
		_dir.day_curtain = curtain.play
		_dir.rest_one_day(SID, true)
		while curtain._text.modulate.a < 0.95:
			await tree.process_frame
		curtain._tween.pause()
	if _dq.toast_panel != null:
		_dq.toast_panel.visible = false
	if view == "toast":
		_dq.show_toast(_dir._learned_text("cotton_palm"))
	if not battles.has(view):
		main_node.call("_snap_camera_to_preset", 0)
	await _frames(30)
	main_node.call("_save_screenshot", out_path)
	tree.quit(0)
