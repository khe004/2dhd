class_name WudangStoryVerify
extends RefCounted

## 看板 #85 无头门禁：--verify-wudang-story
## 按玩家的走法把武当剧情第一批从头演到尾：进山三种走法（动手、花钱、见死不救再补过）→ 解剑石揭底 → 接三招（先输后赢）→
## 拜师 → 松风亭开小灶 → 登册 → 真武大典三场 → 当堂对质（四种处置）→ 清虚五招出师 → 同门送行。
## 全程查：谁都不穿墙、不踩空，对白有人说，演完没有东西留下。

## 轻支线和师姐的小演出（归 wudang-side 管）：截图、录像时的 [季, 日, 是不是夜里]
const LIGHT := {
	"wd_sneak_out": [1, 40, true], "wd_sneak_herb": [1, 40, false], "wd_sneak_tiger": [1, 40, false], "wd_sneak_won": [1, 40, false], "wd_sneak_lost": [1, 40, false], "wd_sneak_cub": [1, 40, false],
	"wd_sneak_noodle": [1, 40, false], "wd_sneak_medicine": [1, 40, true], "wd_sneak_bed": [1, 40, false],
	"wd_god_watch": [1, 70, true], "wd_god_bed": [1, 70, false], "wd_god_tell": [1, 71, false], "wd_god_mine": [1, 71, true],
	"wd_melon": [1, 75, false], "wd_copying": [2, 20, false], "wd_snow_walk": [3, 60, false], "wd_kite": [0, 35, false], "wd_tassel": [2, 20, false],
}
const SID := "wudang"
const MT := "S05_wudang_mountain"
const HALL := "S05_wudang_hall"
const DORM := "S05_wudang_dorm"
const WILD := "S05_wudang_wild"
const DT := 1.0 / 30.0
const BODY_R := 0.2

static var _main: Node
static var _cs: CutscenePlayer
static var _dir: SectStoryDirector
static var _sm: SectManager
static var _dq: DialogueQuestManager
static var _gs: GameStateStore
static var _bm: BattleManager
static var _router: WorldRouter
static var _player: PlayerController
static var _bad: Dictionary = {} # 穿墙、踩空、撞人
static var _played: Array[String] = []
static var _said: Array[String] = []


static func bind(main_node: Node) -> void:
	_main = main_node
	_cs = main_node.get("cutscene_player")
	_dir = main_node.get("sect_story_director")
	_sm = main_node.get("sect_manager")
	_dq = main_node.get("dialogue_quest_manager")
	_gs = main_node.get("game_state")
	_bm = main_node.get("battle_manager")
	_router = main_node.get("world_router")
	_player = main_node.get("player")
	_cs.started.connect(func(id: String) -> void: _played.append(id))


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[WDSTORY_OK] %s %s" % [label, detail])
		else:
			print("[WDSTORY_FAIL] %s FAILED %s" % [label, detail])
			failures.append(label)
	bind(main_node)
	_cs.set_process(false) # 时间全由门禁推进
	_cs.auto_trigger = true

	check.call(_cs.validate_data().is_empty() and _dir.validate_data().is_empty(), "data_valid", str(_cs.validate_data() + _dir.validate_data()))

	# ---------- 1. 动手救人：戳穿假谱 → 先输一场再赢 → 揭底 → 三招先输后赢 → 见掌教
	await fresh()
	check.call(_cs.is_cast_standing("wd_peddler") and _cs.is_cast_standing("wd_stairs") and not _dq.is_npc_spawned("npc_wudang_shen"), "peddler_and_boy_wait_on_the_road")
	await walk(0.0, 44.0, ["墨都没干透"])
	check.call(_played == ["wd_fake_manual"] and str(_gs.get_flag("wudang_fake_manual")) == "seen_through" and not _cs.is_cast_standing("wd_peddler"), "seeing_through_the_manual", str(_played))
	await walk(0.0, 44.0)
	check.call(_played.size() == 1, "peddler_scene_plays_once")
	await walk(0.0, 21.0)
	check.call(_played.size() == 1, "nobody_at_the_stone_before_the_boy")
	await walk(0.0, 35.5, ["放下药篓"])
	check.call(bool(_main.get("in_battle_mode")) and _bm.current_encounter == "wudang_stair_thugs", "fighting_for_the_boy")
	await end_battle(false)
	check.call(_played.back() == "wd_boy_lost" and not _gs.has_flag("wudang_hidden_trial_steps") and _player.position.z > 38.0, "losing_lets_you_try_again", str(_player.position))
	await walk(0.0, 35.5, ["放下药篓"])
	await end_battle(true)
	check.call(str(_gs.get_flag("wudang_hidden_trial_steps")) == "rescued_combat" and _gs.morality == 4, "boy_saved_by_fighting", "善恶 %d" % _gs.morality)
	await walk(0.0, 21.0)
	check.call(_played.back() == "wd_reveal" and _gs.morality == 12 and _in("wudang_trial_shen"), "reveal_leads_into_three_moves", "善恶 %d %s" % [_gs.morality, _bm.current_encounter])
	await end_battle(false, ["再来"])
	check.call(_played.back() == "wd_trial_lost" and _in("wudang_trial_shen"), "losing_three_moves_can_retry_at_once")
	await end_battle(true)
	check.call(_played.slice(-2) == ["wd_trial_won", "wd_meet_master"] and _router.current_region_id == HALL and bool(_sm.get_state(SID)["trial_passed"]) and _gs.inventory_items.has("青露跌打膏"), "three_moves_then_the_hall", str(_played.slice(-3)))
	check.call(_dq.is_dialogue_open and _dq.active_dialogue_npc_id == "npc_wudang_qingxu", "master_speaks_after_the_scene")
	WudangSectVerify._pick(_dq, WudangSectVerify._find_choice(_dq, "拜师"))
	_dq.close_dialogue()
	check.call(_sm.is_member(SID), "joined")

	# ---------- 2. 花钱、买假谱；退回银子
	await fresh()
	_gs.silver = 100
	await walk(0.0, 44.0, ["来一本"])
	check.call(_gs.silver == 50 and _gs.inventory_items.has("《偷抄武当考核捷径剑谱》"), "bought_the_manual")
	await walk(0.0, 35.5, ["这篓药我买了"])
	check.call(_gs.silver == 30 and str(_gs.get_flag("wudang_hidden_trial_steps")) == "rescued_silver", "boy_saved_by_paying")
	await walk(0.0, 21.0)
	check.call(_gs.silver == 80 and _gs.morality >= 10 and _in("wudang_trial_shen"), "money_for_the_manual_returned", "银 %d 善恶 %d" % [_gs.silver, _gs.morality])
	await end_battle(false, ["让我歇会儿"])
	check.call(_dq.is_npc_spawned("npc_wudang_shen") and not bool(_main.get("in_battle_mode")), "she_waits_in_the_plaza")
	# 没钱时买谱和花钱救人两项不出现
	await fresh()
	_gs.silver = 0
	await walk(0.0, 44.0, ["?来一本", "拿来我瞧瞧"])
	check.call(str(_gs.get_flag("wudang_fake_manual")) == "grabbed", "no_money_no_purchase", str(_missing))

	# ---------- 3. 见死不救：被拦下 → 回去安顿药童 → 才揭底
	await walk(0.0, 35.5, ["考核要紧"])
	check.call(str(_gs.get_flag("wudang_hidden_trial_steps")) == "ignored" and _gs.morality == -4, "walked_past_the_boy", "善恶 %d" % _gs.morality)
	await settle()
	check.call(_played.back() == "wd_stairs", "leaving_does_not_replay_at_once", str(_player.position))
	await walk(0.0, 21.0)
	await walk(0.0, 21.0)
	check.call(_played.back() == "wd_reveal_fail" and _played.count("wd_reveal_fail") == 1 and not _in("wudang_trial_shen"), "turned_back_once_at_the_stone", str(_played))
	await walk(0.0, 33.0, ["我背你下山"])
	check.call(str(_gs.get_flag("wudang_hidden_trial_steps")) == "made_good" and not _cs.is_cast_standing("wd_hurt_boy"), "made_it_right")
	await walk(0.0, 21.0)
	check.call(_in("wudang_trial_shen") and _gs.morality >= 10, "second_chance_reaches_the_duel", "善恶 %d" % _gs.morality)
	await end_battle(true)
	_dq.close_dialogue()
	# 没挨骂就自己回头，也认
	await fresh()
	await walk(0.0, 35.5, ["考核要紧"])
	await walk(0.0, 33.0, ["拿着二十两"])
	await walk(0.0, 21.0)
	check.call(not _played.has("wd_reveal_fail") and _in("wudang_trial_shen") and _gs.silver == 480 and _gs.morality >= 10, "turning_back_unasked_counts", "%s 善恶 %d" % [_played, _gs.morality])

	# ---------- 3b. 照实走墨幕：开战前台上的人不撤、操作不放开；打完墨幕没拉完就跳过，也能接着再打
	await fresh()
	_main.set("real_battle_curtain", true)
	_gs.set_flag("wudang_hidden_trial_steps", "rescued_combat")
	_gs.set_morality(4)
	await go(MT, "from_mountain_gate")
	_player.set_pose(Vector3(0.0, -2.0, 21.0), 1, 0)
	_cs.check_triggers()
	var gap := await _until_battle([])
	check.call(gap == "" and _in("wudang_trial_shen"), "stage_holds_until_the_battle", gap)
	_bm.hero.apply_damage(99999, true, _bm.dummies[0].position)
	_bm._check_battle_end()
	while _main.call("is_battle_transition_locked"):
		await tree.process_frame
	_main.call("_on_battle_exit_requested")
	while not _cs.is_playing:
		await tree.process_frame
	_queued_seen = false
	gap = await _until_battle(["再来"])
	check.call(_queued_seen and gap == "" and _in("wudang_trial_shen") and _bm.hero.hp > 0, "retry_under_the_curtain_works", gap)
	_main.set("real_battle_curtain", false)
	await end_battle(true)
	_dq.close_dialogue()

	# ---------- 3c. 旧档：答过老三问、善恶不够十，接完三招也拜得了师
	await fresh()
	_dir.import_state({"schema_version": 1, "story": {SID: {"trial_questions_passed": true}}})
	await go(MT, "from_mountain_gate")
	_dq.open_dialogue_for_npc("npc_wudang_shen")
	WudangSectVerify._pick(_dq, WudangSectVerify._find_choice(_dq, "接她三招"))
	await settle()
	await end_battle(true)
	WudangSectVerify._pick(_dq, WudangSectVerify._find_choice(_dq, "拜师"))
	_dq.close_dialogue()
	check.call(_sm.is_member(SID), "old_save_can_still_join", "善恶 %d" % _gs.morality)

	# ---------- 4. 入门次日：屋里叫起，或直接出门都会去松风亭
	for indoors: bool in [true, false]:
		await fresh()
		join()
		await go(DORM if indoors else MT, "from_yard" if indoors else "from_mountain_gate")
		_played.clear()
		await settle()
		check.call(_played.is_empty(), "no_wake_up_on_the_first_day_%s" % indoors)
		_dir.rest_one_day(SID, true)
		await settle()
		check.call(_played == (["wd_knock", "wd_pavilion"] if indoors else ["wd_pavilion"]) and _gs.has_flag("wudang_morning_sparring_habit") and _router.current_region_id == MT, "pavilion_practice_%s" % indoors, str(_played))
		check.call(_said.any(func(t: String) -> bool: return t.begins_with("石小满！起来")), "sister_calls_hero_by_name_%s" % indoors)
		check.call(_dir.check_cond(SID + ":member") and not _player.controls_locked and _player.position.distance_to(Vector3(0.0, 0.04, 6.0)) < 0.3, "back_in_the_plaza_%s" % indoors, str(_player.position))

	# ---------- 4b. 后山松岭的脚印石壁：门里的人走近才看出门道
	for member: bool in [false, true]:
		await fresh()
		if member:
			join()
		await go("S05_wudang_wild", "from_yard")
		var wall := Vector2(26.0, -13.0)
		_played.clear()
		_player.set_pose(Vector3(wall.x, WildGround.walk_height(wall), wall.y), 3, 0)
		await settle()
		check.call(_played == (["wd_footprints"] if member else []) and not _player.controls_locked, "footprints_wall_%s" % ("member" if member else "stranger"), str(_played))

	# ---------- 5. 大典：登册 → 次日 → 三场 → 对质的四种处置
	var ends := {}
	for row: Array in [["catch", ["借力打力"], [true, true, true], ["是香客", "拿下", "往左看"]], ["trace", ["抢先出手"], [false, true, true], ["是香客", "假意放他", "光顾着"]],
			["bribe", ["借力打力"], [true, true, false], ["是香客", "收下银票"]], ["wrong", ["抢先出手"], [true, false, false], ["是挑水的杂役"]]]:
		var id: String = row[0]
		await fresh()
		join()
		_skip = id in ["trace", "wrong"] # 两条线一路按跳过，结果要和看完一样
		_gs.set_flag("wudang_morning_sparring_habit", true)
		_sm.grant_renown(SID, 60 - _sm.get_renown(SID))
		WudangSectVerify._old_hand(_sm)
		_sm.try_promote(SID)
		var indoors := id == "catch" or id == "bribe"
		await go(DORM if indoors else MT, "from_yard" if indoors else "from_mountain_gate")
		_main.martial_meridian_system.reset_to_starter_state(false)
		if id == "catch": # 从宋明远那儿登册，掌教叫去大殿传拳
			await go(MT, "from_mountain_gate")
			_dq.open_dialogue_for_npc("npc_wudang_song")
			WudangSectVerify._pick(_dq, WudangSectVerify._find_choice(_dq, "登册"))
			WudangSectVerify._pick(_dq, WudangSectVerify._find_choice(_dq, "登册应战"))
			for i in range(20):
				if not _dq.is_dialogue_open:
					break
				_dq.advance_dialogue()
			await settle()
			check.call(_played.slice(-3) == ["wd_called", "wd_teach_fist", "wd_fireside"] and _router.current_region_id == "S05_wudang_alchemy" and _main.martial_meridian_system.is_learned("taiji_fist") and not _player.controls_locked, "master_teaches_fist_before_ceremony", str(_played.slice(-3)))
			await go(DORM, "from_yard")
		else:
			_dir.start_arc(SID)
		await settle()
		check.call(not _played.has("wd_dadian"), "%s_nothing_before_tomorrow" % id)
		_gs.advance_day(1)
		await settle(row[1])
		check.call(_played.slice(-2) == ["wd_dadian", "wd_bout1"] and _played.has("wd_dadian_wake") == indoors and _in("wudang_arena_tiebi"), "%s_ceremony_opens_with_bout_one" % id, str(_played.slice(-3)))
		var won: Array = row[2]
		var morning := _sm.current_day
		var clues := 0
		for i in range(3):
			# 两场之间：catch 喝药、查两处，bribe 听破绽、第二回不查，别的喝药、查两处
			var wants: Array = {"catch": [["先喝药", "翻炉底"], ["先喝药", "问来人"]], "bribe": [["说说下一个", "查泉眼"], ["说说下一个", "不查了"]]}.get(id, [["先喝药", "查泉眼"], ["先喝药", "翻炉底"]])[i] if i < 2 else row[3]
			_bm.hero.hp = maxi(1, roundi(_bm.hero.max_hp * 0.3))
			if i == 2 and won[i]: # 黑袍分两段：前一段打完他摘手套，接着打
				await end_battle(true)
				check.call(_played.back() == "wd_frost" and _in("wudang_arena_heipao_frost") and _bm.stage.has_node(FrostRim.NODE) and int(_dir.get_story(SID)["arena_bout"]) == 2, "%s_black_robe_second_half" % id, str(_played.back()))
				check.call(roundi(100.0 * _bm.hero.hp / _bm.hero.max_hp) == 60, "%s_breath_before_second_half" % id, "%d/%d" % [_bm.hero.hp, _bm.hero.max_hp])
				_bm.hero.hp = maxi(1, roundi(_bm.hero.max_hp * 0.3))
			await end_battle(won[i], wants)
			check.call(_played.has("wd_bout%d_%s" % [i + 1, "win" if won[i] else "lose"]), "%s_bout_%d_result_scene" % [id, i + 1], str(_played.slice(-3)))
			if i < 2:
				check.call(_played.slice(-2) == ["wd_sick%d" % (i + 1), "wd_bout%d" % (i + 2)] and _in(["wudang_arena_shuangdao", "wudang_arena_heipao"][i]) and _sm.current_day == morning, "%s_bout_%d_follows_at_once" % [id, i + 2], str(_played.slice(-3)))
				clues += 0 if id == "bribe" and i == 1 else 1
				check.call((_dir.get_story(SID)["clues"] as Array).size() == clues, "%s_break_%d_clue" % [id, i + 1], str(_dir.get_story(SID)["clues"]))
				var hp := roundi(100.0 * _bm.hero.hp / _bm.hero.max_hp)
				var healed := id != "bribe"
				var base := 55 if won[i] else 45
				check.call(hp == base + (25 if healed else 0), "%s_break_%d_hp" % [id, i + 1], "%d%%" % hp)
				check.call(bool(_dir.get_story(SID)["arena_edge"]) == not healed, "%s_break_%d_edge" % [id, i + 1])
		check.call(_played.has("wd_gate") == won[2] and _bm._stages.values().all(func(s: Node) -> bool: return not s.has_node(FrostRim.NODE)), "%s_gate_only_after_a_win" % id)
		ends[id] = [_sm.get_fortune(SID), _played.back(), int(_dir.get_story(SID)["arc_stage"]), _said.has("武当声望日隆") or _said.any(func(t: String) -> bool: return t.contains("真传玉牌你拿着"))]
		check.call(_played.slice(-2) == (["wd_verdict", "wd_chestnuts"] if id in ["catch", "trace"] else [_played[-2], "wd_verdict"]) and int(_dir.get_story(SID)["arc_stage"]) == SectStoryDirector.ARC_DONE and _gs.inventory_items.has("「衡」字乌木筹") == won[2], "%s_verdict_closes_the_ceremony" % id, str(ends[id]))
		check.call(not _cs.is_cast_standing("wd_bouts") and _dq.npc_region("npc_wudang_song") == MT, "%s_everyone_goes_home" % id)
		if id == "catch":
			# ---------- 6. 出师：大殿里五招 → 文牒和纯阳佩 → 同门送行
			_sm.try_promote(SID)
			_main.martial_meridian_system.learned_internal_ranks["art_wudang_chunyang"] = 4
			await go(HALL, "from_yard")
			_dq.open_dialogue_for_npc("npc_wudang_qingxu")
			WudangSectVerify._pick(_dq, WudangSectVerify._find_choice(_dq, "出师"))
			for best in [0, 1, 0]:
				WudangSectVerify._pick(_dq, best)
			WudangSectVerify._pick(_dq, WudangSectVerify._find_choice(_dq, "赐招"))
			await settle()
			check.call(_in("wudang_grad_qingxu"), "graduation_fight_starts")
			await end_battle(true)
			check.call(_dir.get_story(SID)["insight"] in ["sword", "fist"] and not bool(_gs.get_flag("wudang_farewell_road", false)), "vigil_on_the_way_out", str(_dir.get_story(SID)["insight"]))
			check.call(_played.slice(-3) == ["wd_farewell_hall", "wd_vigil", "wd_farewell_road"] and str(_sm.get_state(SID)["status"]) == SectManager.STATUS_GRADUATED and _gs.inventory_items.has("纯阳佩") and _gs.inventory_items.has("桂花糕") and _router.current_region_id == MT and not _player.controls_locked, "graduated_and_seen_off", str(_played.slice(-3)))
			# 悟完就关了窗口：东西还没送。读档出了大殿，送行接着演，只演一次
			_gs.set_flag("wudang_farewell_road", true)
			_gs.inventory_items.erase("桂花糕")
			# 还没坐那一夜就出殿，不能先送行
			var kept := str(_dir.get_story(SID)["insight"])
			_dir.get_story(SID)["insight"] = ""
			await go(HALL, "from_yard")
			_played.clear()
			await go(MT, "from_hall")
			await settle()
			check.call(_played.is_empty() and bool(_gs.get_flag("wudang_farewell_road", false)), "no_farewell_before_vigil", str(_played))
			_dir.get_story(SID)["insight"] = kept
			await go(HALL, "from_yard")
			await settle()
			_played.clear()
			await go(MT, "from_hall")
			await settle()
			await go(HALL, "from_yard")
			await go(MT, "from_hall")
			await settle()
			check.call(_played == ["wd_farewell_road"] and _gs.inventory_items.has("桂花糕") and not bool(_gs.get_flag("wudang_farewell_road", false)), "farewell_road_resumes_after_quit", str(_played))
			# 早先出师、没坐过这一夜的旧存档：回大殿跟掌教说一声就能补，坐完还在殿里
			_dir.get_story(SID)["insight"] = ""
			await go(HALL, "from_yard")
			_dq.open_dialogue_for_npc("npc_wudang_qingxu")
			WudangSectVerify._pick(_dq, WudangSectVerify._find_choice(_dq, "观摩一夜"))
			await settle()
			check.call(_played.back() == "wd_vigil" and str(_dir.get_story(SID)["insight"]) != "" and _router.current_region_id == HALL and not _player.controls_locked, "old_graduate_keeps_vigil", str(_played.slice(-2)))
			# 打赢老虎接着演悟出虎爪手；隔天再打赢就不演了
			await go(WILD, "from_yard")
			_player.set_pose(Vector3(-24.4, WildGround.walk_height(Vector2(-24.4, -3.6)), -3.6), 3, 0)
			for again: bool in [false, true]:
				_played.clear()
				_main.call("request_encounter_battle", "houshan_tiger", true)
				await end_battle(true)
				check.call(_played == ([] if again else ["wd_tiger_claw"]) and _main.martial_meridian_system.is_learned("tiger_claw") and not _player.controls_locked, "tiger_scene_%s" % ("not_twice" if again else "plays"), str(_played))
	check.call(ends["catch"][0] == SectManager.FORTUNE_PROSPER and ends["trace"][0] == SectManager.FORTUNE_PROSPER and ends["wrong"][0] == SectManager.FORTUNE_DECLINE, "endings_follow_the_choices", str(ends))
	_skip = false
	check.call(ends["catch"][3] and (ends["bribe"][0] == SectManager.FORTUNE_PROSPER) == ends["bribe"][3], "last_words_match_the_ending", str(ends))

	# ---------- 6b. 旧档停在大典中途：次日才开场；收过黑钱的不再给收钱的选项
	await fresh()
	join()
	_gs.set_flag("wudang_morning_sparring_habit", true)
	_sm.grant_renown(SID, 60 - _sm.get_renown(SID))
	WudangSectVerify._old_hand(_sm)
	_sm.try_promote(SID)
	_dir.start_arc(SID)
	_dir.import_state({"schema_version": 1, "story": {SID: {"arc_stage": 2, "contract_taken": true}}})
	check.call(not _dir.check_cond(SID + ":arc_day") and _dir.check_cond(SID + ":bribed"), "old_midarc_save_opens_tomorrow")
	_gs.advance_day(1)
	check.call(_dir.check_cond(SID + ":arc_day"), "old_midarc_save_opens_next_day")
	_dir.get_story(SID)["arc_stage"] = SectStoryDirector.ARC_VERDICT
	await settle(["是香客", "?收下银票", "拿下"])
	check.call(_sm.is_member(SID) and bool(_dir.get_story(SID)["poisoner_caught"]), "no_second_bribe")

	# ---------- 7. 跳过不漏结果
	await fresh()
	_gs.silver = 100
	_player.set_pose(Vector3(0.0, 0.0, 44.0), 0, 0)
	_cs.check_triggers()
	_cs.skip()
	check.call(_cs.is_playing and _cs._waiting == "choice", "skip_stops_at_the_choice")
	await settle(["来一本"])
	check.call(_gs.silver == 50 and str(_gs.get_flag("wudang_fake_manual")) == "bought", "skipping_keeps_results")

	for b: String in _bad:
		print("[WDSTORY_CLIP] %s @ %s" % [b, _bad[b]])
	for u: String in _uneven:
		print("[WDSTORY_UNEVEN] ", u)
	check.call(_uneven.is_empty(), "talkers_stand_level", "%d 处" % _uneven.size())
	check.call(_bad.is_empty(), "nobody_walks_through_things", "%d 处" % _bad.size())
	var missed := _cs.scenes.keys().filter(func(id: String) -> bool: return id.begins_with("wd_") and not id.begins_with("wd_ring_") and not id.begins_with("wd_hour_") and not id in ["wd_roof", "wd_old_register"] and not LIGHT.has(id) and not _gs_seen.has(id)) # 支线归 wudang-side
	check.call(missed.is_empty(), "every_scene_was_played", str(missed))
	check.call(_missing.is_empty(), "every_wanted_choice_was_there", str(_missing))
	if failures.is_empty():
		print("[WDSTORY_VERIFY_PASS] All %d wudang story checks passed!" % int(stats["passed"]))
	else:
		print("[WDSTORY_VERIFY_FAIL] %d failures, %d passed: %s" % [failures.size(), int(stats["passed"]), str(failures)])
	tree.quit(0 if failures.is_empty() else 1)


static var _skip := false
static var _queued_seen := false # 真的排过队等墨幕
static var _uneven := {}
static var _gs_seen: Dictionary = {}
static var _missing: Array[String] = [] # 想选却没出现的选项


static func _in(encounter: String) -> bool:
	return bool(_main.get("in_battle_mode")) and _bm.current_encounter == encounter


## 从头来过：没进过山，站在山门外
static func fresh() -> void:
	if bool(_main.get("in_battle_mode")):
		_main.call("_exit_battle_immediate")
	_cs.abort()
	_dq.close_dialogue()
	for f: String in _gs.global_flags.keys():
		if f.begins_with("wudang_") or f.begins_with("cs_seen_wd_"):
			_gs.global_flags.erase(f)
	_sm.reset_states()
	_dir.reset_story()
	_gs.inventory_items.clear()
	_gs.set_morality(0)
	_gs.silver = 500
	_gs.stamina = _gs.max_stamina
	(_main.get("martial_meridian_system") as MartialMeridianSystem).reset_to_showcase_state(false)
	_said.clear()
	await go(MT, "from_mountain")
	_played.clear()


static func join() -> void:
	_gs.set_morality(15)
	_dir.pass_trial_steps(SID)
	_sm.pass_trial(SID)
	_sm.join_sect(SID)


static func go(region: String, spawn: String) -> void:
	_router.travel_to("C01_luoyang_city", "from_east_road", true)
	_router.travel_to(region, spawn, true)
	for i in range(3):
		await _main.get_tree().physics_frame
		await _main.get_tree().process_frame


## 走到一处，触发了就演完；wants 是依次要选的选项，前面带 ? 的不该出现
static func walk(x: float, z: float, wants: Array = []) -> void:
	_player.set_pose(Vector3(x, RegionWudangMountain.sample_walkable_height(Vector2(x, z)), z), 1, 0)
	await settle(wants)


## 一直演到没有新的演出、也没有等着开的战斗
static func settle(wants: Array = []) -> void:
	var left := wants.duplicate()
	var quiet := 0
	for i in range(60000):
		if _cs.is_playing:
			quiet = 0
			_gs_seen[_cs.scene_id] = true
			var before := _router.current_region_id
			_cs.tick(DT)
			_look()
			if _cs._waiting == "say":
				var t := _cs.ui.view.text_lbl.text # 玩家看到的字，名字已经换好
				if not _said.has(t):
					_said.append(t)
				if not _skip:
					_check_level()
				if _skip:
					_cs.skip()
				else:
					_cs.advance()
			elif _cs._waiting == "choice":
				_choose(left)
			elif _cs._waiting == "battle":
				await _main.get_tree().process_frame
			if _router.current_region_id != before: # 换了地图，碰撞体要等物理帧才在
				await _main.get_tree().physics_frame
				await _main.get_tree().physics_frame
		else:
			quiet += 1
			await _main.get_tree().process_frame
			if bool(_main.call("is_battle_transition_locked")): # 墨幕还没拉完
				quiet = 0
			if quiet > 6 or bool(_main.get("in_battle_mode")):
				break
			if not _cs.start_queued():
				_cs.check_triggers()
	var dim: float = (_main.get("atmosphere_system") as AtmosphereSystem).get_cinematic_dim()
	if not _cs.is_playing and (_cs.fx.fx_count() > 0 or dim > 0.001): # 戏里的火光、气劲、压暗，收场或进战斗后都得收干净
		_missing.append("戏收了光影还在：%d 件，压暗 %.2f" % [_cs.fx.fx_count(), dim])
	for w: String in left:
		_missing.append("%s（在 %s，锁 %s 战 %s 墨幕 %s 话 %s）" % [w, _player.position, _player.controls_locked, _main.get("in_battle_mode"), _main.call("is_battle_transition_locked"), _dq.is_dialogue_open])


## 开口的人和主角挨着说话，脚下得在一条水平线上（镜头朝正北，前后差一点画面上就是一高一低）
static func _check_level() -> void:
	var who := str(_cs._last_say["who"])
	if not _cs.actors.has("hero") or who == "hero":
		return
	var a: Vector3 = (_cs.actors["hero"] as CutsceneActor).get_pos()
	var b: Vector3 = (_cs.actors[who] as CutsceneActor).get_pos()
	var dz := absf(a.z - b.z)
	if absf(a.x - b.x) < 3.2 and dz > 0.05 and dz < 1.4: # 再远就是一上一下对着，看得出是故意的
		_uneven["%s/%s 主角 (%.2f, %.2f) 对方 (%.2f, %.2f)" % [_cs.scene_id, who, a.x, a.z, b.x, b.z]] = true


## 一路跳过到真的进了战斗，按真实帧走。返回中途哪里漏了：演出先收了场，或操作被放开
static func _until_battle(wants: Array) -> String:
	var left := wants.duplicate()
	for i in range(900):
		if bool(_main.get("in_battle_mode")) and not _cs.is_playing and not bool(_main.call("is_battle_transition_locked")):
			return ""
		if not bool(_main.get("in_battle_mode")) and (not _cs.is_playing or not _player.controls_locked):
			return "第 %d 帧：演出 %s 锁 %s" % [i, _cs.is_playing, _player.controls_locked]
		if _cs.is_playing:
			_cs.tick(DT)
			if _cs._waiting == "choice":
				_choose(left)
			elif _cs._waiting != "battle":
				_cs.skip()
		_queued_seen = _queued_seen or _dir._queued_fight.is_valid()
		await _main.get_tree().process_frame
	return "一直没开打"


static func _choose(left: Array) -> void:
	var labels := _cs._options.map(func(o: Dictionary) -> String: return str(o["label"]))
	while not left.is_empty() and str(left[0]).begins_with("?"):
		var no := str(left.pop_front()).substr(1)
		if labels.any(func(l: String) -> bool: return l.contains(no)):
			_missing.append("不该有：" + no)
	for i in range(labels.size()):
		if not left.is_empty() and str(labels[i]).contains(str(left[0])):
			left.pop_front()
			_cs.choose(i)
			return
	_missing.append("%s 里没有要选的 %s：%s" % [_cs.scene_id, left, labels])
	_cs.choose(labels.size() - 1)


static func end_battle(win: bool, wants: Array = []) -> void:
	if win:
		for d in _bm.dummies:
			d.apply_damage(99999, true, _bm.hero.position)
	else:
		_bm.hero.apply_damage(99999, true, _bm.dummies[0].position)
	_bm._check_battle_end()
	_main.call("_exit_battle_immediate")
	await settle(wants)


## 台上的人有没有穿墙、踩空、叠在一起
static func _look() -> void:
	if not _cs.is_playing or _cs.ui.fade_rect.color.a > 0.98:
		return
	for e in _dq.active_npc_entries: # 离了场的人不能还在地图上站着
		if str(e["npc_id"]) == "npc_wudang_song" and (e["node"] as Node3D).visible and _cs.scene_id.begins_with("wd_bout"):
			_bad[_cs.scene_id + " 宋明远还在场"] = (e["node"] as Node3D).position
	var space := _player.get_world_3d().direct_space_state
	for id: String in _cs.actors:
		var a := _cs.actors[id] as CutsceneActor
		if a.player == null and not a.visible:
			continue
		var p := a.get_pos()
		var key := "%s/%s" % [_cs.scene_id, id]
		if _player._sample_current_walkable_height(Vector2(p.x, p.z), false) < -900.0:
			_bad[key + " 踩空"] = p.snapped(Vector3.ONE * 0.1)
		var q := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = BODY_R
		q.shape = ball
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.75, 0.0))
		q.exclude = [_player.get_rid()]
		for hit: Dictionary in space.intersect_shape(q, 2):
			var body := hit["collider"] as CollisionObject3D
			var owner_id := body.shape_find_owner(int(hit["shape"]))
			var cs3 := body.shape_owner_get_owner(owner_id) as CollisionShape3D
			var what := "%s %s" % [cs3.global_position.snapped(Vector3.ONE * 0.1), cs3.shape.size if cs3.shape is BoxShape3D else cs3.shape.radius if cs3.shape is CylinderShape3D else ""]
			_bad["%s 穿过 %s" % [key, what]] = p.snapped(Vector3.ONE * 0.1)
		for other: String in _cs.actors:
			var o := _cs.actors[other] as CutsceneActor
			if other > id and (o.visible or o.player != null) and Vector2(p.x - o.get_pos().x, p.z - o.get_pos().z).length() < BODY_R * 2.0 and absf(p.y - o.get_pos().y) < 0.3: # 踩着肩膀、从头上翻过去不算
				_bad["%s 撞上 %s" % [key, other]] = p.snapped(Vector3.ONE * 0.1)


# ------------------------------------------------------------------ 实机截图（--capture-wudang-story=<目录>,<演出 id>[+<演出 id>…][,<每次选第几项>]）

## 直接从某一段演起，每句话、每个标题卡、每个选项各截一张；"none" 只摆好人不演，截平时的样子
static func capture(main_node: Node, spec: String) -> void:
	var arg := spec.split(",")
	var pick := int(arg[2]) - 1 if arg.size() > 2 else 0
	bind(main_node)
	_cs.set_process(false)
	_cs.auto_trigger = true
	RenderingServer.render_loop_enabled = false # 只在截图那几帧渲染
	for id in arg[1].split("+"):
		await fresh()
		var cast: Dictionary = _cs.casts[_cs.scenes[id]["cast"]]
		var region := str(cast["region"])
		var hero: Array = {"wd_fake_manual": [0.0, 46.0], "wd_stairs": [0.0, 37.4], "wd_hurt_boy": [0.0, 35.0], "wd_reveal": [0.0, 25.0], "wd_reveal_fail": [0.0, 25.0], "wd_footprints": [25.4, -12.4], "wd_tiger_claw": [-24.4, -3.6]}.get(id, [0.0, 6.0])
		if id == "wd_vigil":
			join()
			_sm.get_state(SID)["status"] = SectManager.STATUS_GRADUATED
			_main.martial_meridian_system.reset_to_starter_state(false)
			if pick == 1: # 第二种：练拳掌的
				_main.martial_meridian_system.learn("cotton_palm")
				_main.martial_meridian_system.learned_skill_ranks["cotton_palm"] = 5
		if id == "wd_farewell_hall" or id == "wd_farewell_road" or id in ["wd_verdict", "wd_gate", "wd_chestnuts", "wd_frost"] or id.begins_with("wd_bout") or id.begins_with("wd_sick"):
			join()
			WudangSectVerify._old_hand(_sm)
			_gs.set_flag("wudang_morning_sparring_habit", true)
			_sm.grant_renown(SID, 60)
			_sm.try_promote(SID)
			_dir.start_arc(SID)
			_dir.open_arena(SID, "yield")
		if id == "wd_verdict":
			_dir.get_story(SID)["arena_wins"] = 2
			_dir.get_story(SID)["arc_stage"] = SectStoryDirector.ARC_VERDICT
		if id == "wd_hurt_boy" or id == "wd_reveal_fail":
			_gs.set_flag("wudang_hidden_trial_steps", "ignored")
		if id.begins_with("wd_ring") or id in ["wd_roof", "wd_old_register"]:
			join()
			_gs.world_calendar.merge({"season_index": 2, "day": 45}, true) # 八月十五
			_dir.side.night = id not in ["wd_ring_bed", "wd_old_register"]
		if LIGHT.has(id):
			join()
			_gs.world_calendar.merge({"season_index": LIGHT[id][0], "day": LIGHT[id][1]}, true)
			_dir.side.night = LIGHT[id][2]
			_router.encounters_off = true
			_gs.set_flag("wudang_shen_owes", pick == 0)
		if id.begins_with("wd_hour"):
			join()
			_gs.world_calendar.merge({"season_index": 2 if id in ["wd_hour_out", "wd_hour_door"] else 3, "day": 69 if id in ["wd_hour_out", "wd_hour_door"] else 20}, true)
			_dir.side.night = id not in ["wd_hour_tea", "wd_hour_knock"]
			_dir.side.rain = id in ["wd_hour_rain", "wd_hour_wolves", "wd_hour_late", "wd_hour_beaten"]
			_router.encounters_off = true
			_gs.set_flag("wudang_rain_rush", pick == 0)
			_gs.set_flag("wudang_ye_message", pick == 0)
		await go(region, {HALL: "from_yard", DORM: "from_yard", "S05_wudang_wild": "from_yard"}.get(region, "from_mountain_gate"))
		_router.travel_to(region, {HALL: "from_yard", DORM: "from_yard", "S05_wudang_wild": "from_yard", "S05_wudang_alchemy": "from_yard"}.get(region, "from_mountain_gate"), true)
		if region == MT:
			_player.set_pose(Vector3(float(hero[0]), RegionWudangMountain.sample_walkable_height(Vector2(float(hero[0]), float(hero[1]))), float(hero[1])), 1, 0)
		elif region == "S05_wudang_wild":
			_player.set_pose(Vector3(float(hero[0]), WildGround.walk_height(Vector2(float(hero[0]), float(hero[1]))), float(hero[1])), 3, 0)
		_main.call("_snap_camera_to_preset", 0)
		await _main.get_tree().process_frame
		await CutsceneDemo._shot(_main, arg[0], id + "_00")
		_cs.play(id, "east")
		var n := 1
		var card := false
		for i in range(9000):
			if not _cs.is_playing or _cs.scene_id != id:
				break
			_cs.tick(DT)
			await _main.get_tree().process_frame
			if _cs.ui.card.visible and _cs.ui.card.modulate.a >= 0.99 and not card:
				card = true
				await CutsceneDemo._shot(_main, arg[0], "%s_%02d_title" % [id, n])
				n += 1
			elif not _cs.ui.card.visible:
				card = false
			if _cs._waiting == "say" or _cs._waiting == "choice":
				for k in range(45): # 等镜头和动作停稳、字出完
					_cs.tick(DT)
				await _main.get_tree().process_frame
				if _cs._waiting == "say" or _cs._waiting == "choice":
					await CutsceneDemo._shot(_main, arg[0], "%s_%02d" % [id, n])
					n += 1
				if _cs._waiting == "choice":
					_cs.choose(mini(pick, _cs._options.size() - 1))
				else:
					_cs.advance()
			elif _cs._waiting == "battle":
				for k in range(8): # 让战斗真的开起来，下一段再退出
					await _main.get_tree().process_frame
				break
		_cs.abort()
	_main.get_tree().quit(0)


## 录像里替玩家按键跟踪：踩着他走过的脚印走，他一停就站住
static var _tracks: Array[Vector3] = []


static func _film_tail() -> void:
	var tail := _dir.side.tail
	var push := Vector2.ZERO
	if tail == null:
		_tracks.clear()
	else:
		var him := tail.actor.position
		if _tracks.is_empty() or _tracks.back().distance_to(him) > 0.4:
			_tracks.append(him)
		while _tracks.size() > 1 and Vector2(_tracks[0].x - _player.position.x, _tracks[0].z - _player.position.z).length() < 0.35:
			_tracks.pop_front()
		if not tail.over and not tail.mood in [SectTail.Mood.ALERT, SectTail.Mood.LOOK] and tail.gap() > 4.4:
			push = Vector2(_tracks[0].x - _player.position.x, _tracks[0].z - _player.position.z).normalized()
	for k: Array in [["move_left", -push.x], ["move_right", push.x], ["move_up", -push.y], ["move_down", push.y]]:
		if float(k[1]) > 0.35:
			Input.action_press(k[0])
		else:
			Input.action_release(k[0])


## 录像（--capture-wudang-film=<演出 id>[,<依次选第几项>…]）：大典从这一段一路演到底，对白自动翻，战斗里对手出一招再判主角胜
## godot --path <工程> --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -- --capture-wudang-film=wd_bout1,1,1,1,3
static func film(main_node: Node, spec: String) -> void:
	var arg := spec.split(",")
	var picks := Array(arg.slice(1)).map(func(s: String) -> int: return int(s) - 1)
	var tree := main_node.get_tree()
	bind(main_node)
	if OS.has_environment("DEMO_NO_DOF"): # 同 skill_demo.gd：云端软件渲染，景深会糊掉整张
		_main.set("dof_enabled", false)
		_main.call("_apply_dof", false)
	_cs.auto_trigger = true
	await fresh()
	var visiting := arg[0].begins_with("guest_") # 散修的戏：没拜师
	if visiting:
		SectGuestVerify.set_stage(_dir, _main.get("martial_meridian_system"), _gs, arg[0])
	else:
		join()
		WudangSectVerify._old_hand(_sm)
		_gs.set_flag("wudang_morning_sparring_habit", true)
		_sm.grant_renown(SID, 60)
		_sm.try_promote(SID)
	var ring := {"wd_ring_night": 0, "wd_old_register": 1, "wd_roof": 3, "wd_ring_open": 3, "wd_ring_lost": 3} # 《没有她名字的擂台》从哪一步录起
	var hour := {"wd_hour_out": 0, "wd_hour_rain": 1, "wd_hour_wolves": 1, "wd_hour_tea": 2} # 《半个时辰》
	if visiting:
		pass
	elif ring.has(arg[0]):
		_gs.world_calendar.merge({"season_index": 2, "day": 45}, true)
		_dir.get_story(SID)["side"] = {"ring_name": {"step": ring[arg[0]], "done": []}}
		_gs.set_flag("wudang_gong_truth", true)
		_dir.side.night = arg[0] != "wd_old_register"
	elif hour.has(arg[0]):
		_gs.world_calendar.merge({"season_index": 2 if arg[0] == "wd_hour_out" else 3, "day": 69 if arg[0] == "wd_hour_out" else 20}, true)
		_dir.get_story(SID)["side"] = {"ring_name": {"step": 4, "done": []}, "half_hour": {"step": hour[arg[0]], "done": []}}
		_gs.set_flag("wudang_ye_message", true)
		_dir.side.night = arg[0] != "wd_hour_tea"
		_dir.side.rain = arg[0] in ["wd_hour_rain", "wd_hour_wolves"]
		_router.encounters_off = true
	elif LIGHT.has(arg[0]):
		var when: Array = LIGHT[arg[0]]
		_gs.world_calendar.merge({"season_index": when[0], "day": when[1]}, true)
		_dir.get_story(SID)["side"] = {} if arg[0].begins_with("wd_sneak") else {"sneak": {"step": 1, "done": []}, "tea_god": {"step": 2 if arg[0] == "wd_god_tell" else 1, "done": []}}
		_dir.side.night = when[2]
		_router.encounters_off = _dir.side.night
	elif arg[0] == "wd_farewell_road": # 两条支线都做过，看系剑穗
		_gs.world_calendar.merge({"season_index": 0, "day": 35}, true)
		_dir.get_story(SID)["side"] = {"ring_name": {"step": 4, "done": []}, "sneak": {"step": 1, "done": []}}
	else:
		_dir.start_arc(SID)
		_gs.advance_day(1)
		_dir.open_arena(SID, "yield")
	var region := str(_cs.casts[_cs.scenes[arg[0]]["cast"]]["region"])
	_router.travel_to(region, "from_yard" if region != MT else "from_mountain_gate", true)
	if region == MT:
		_player.set_pose(Vector3(0.0, RegionWudangMountain.sample_walkable_height(Vector2(0.0, 6.0)), 6.0), 1, 0)
	_main.call("_snap_camera_to_preset", 0)
	for p: CPUParticles3D in [_main.get("atmosphere_system").spring_petals, _main.get("atmosphere_system").spring_catkins, _main.get("atmosphere_system").autumn_maple_leaves]:
		p.visible = p.emitting
	_cs.play(arg[0], "east")
	_cs.auto_play = true
	var quiet := 0
	while quiet < 60:
		await tree.process_frame
		quiet = 0 if _cs.is_playing or bool(_main.get("in_battle_mode")) or _dir.side.tail != null or _dir._queued_fight.is_valid() else quiet + 1
		_film_tail()
		_cs.auto_play = true
		if _cs._waiting == "choice":
			await tree.create_timer(1.6).timeout
			_cs.choose(mini(picks.pop_front() if not picks.is_empty() else 0, _cs._options.size() - 1))
		elif bool(_main.get("in_battle_mode")) and not _cs.is_playing:
			_bm.set_simulation_frozen(true)
			_bm.set_combat_rng_override(0.99)
			await tree.create_timer(1.6).timeout
			var foe := _bm.dummies[0]
			foe.set_grid_cell(_bm.hero.grid_cell + Vector2i(2, 0), true)
			foe.face_toward_cell(_bm.hero.grid_cell)
			foe.base_move = 1
			foe.enemy_skill_ids.assign([foe.enemy_skill_ids.filter(func(s: String) -> bool: return s.contains("sweep") or s.contains("rush"))[0] if _bm.current_encounter.contains("heipao") else foe.enemy_skill_ids[0]])
			foe.enemy_cooldowns = {foe.enemy_skill_ids[0]: 0}
			foe.qi = foe.max_qi
			await _bm._execute_bandit_turn(foe, false)
			await tree.create_timer(0.6).timeout
			for d: BattleUnit in _bm.dummies:
				d.apply_damage(99999, true, _bm.hero.position)
			_bm._check_battle_end()
			await tree.create_timer(1.6).timeout
			_main.call("_exit_battle_immediate")
	tree.quit(0)
