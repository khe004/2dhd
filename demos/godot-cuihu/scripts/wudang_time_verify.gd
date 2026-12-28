class_name WudangTimeVerify
extends RefCounted

## 看板 #101、#109 无头门禁：--verify-wudang-time
## 武当按月过日子：年历写法、静坐到下月、闭关、大典和出师的日子、山上换季、旧存档换算、每月一桩的同门小事，
## 还有巡山和打水真要走一趟：接差事 → 去后山把几处看完 → 路上的事 → 回来回话。

const SID := WudangPlayVerify.SID
const MT := WudangPlayVerify.REGION
const WILD := "S05_wudang_wild"
const ALCHEMY := "S05_wudang_alchemy"
const ENFORCER := WudangPlayVerify.ENFORCER
const STEWARD := WudangPlayVerify.STEWARD
const PATROL := "wd_night_patrol"
const WATER := "wd_spring_water"

static var _dir: SectStoryDirector
static var _sm: SectManager
static var _dq: DialogueQuestManager
static var _gs: GameStateStore
static var _router: WorldRouter
static var _atmo: AtmosphereSystem
static var _player: PlayerController


static func _bind(main_node: Node) -> void:
	WudangPlayVerify._bind(main_node)
	_dir = WudangPlayVerify._dir
	_sm = WudangPlayVerify._sm
	_dq = WudangPlayVerify._dq
	_gs = WudangPlayVerify._gs
	_router = main_node.get("world_router")
	_atmo = main_node.get("atmosphere_system")
	_player = main_node.get("player")


## 从四月初一入门，头一夜已经过了
static func _start() -> void:
	WudangPlayVerify._fresh()
	_gs.world_calendar = {"year": 1, "season_index": 1, "day": 1, "shichen_index": 4}
	_sm.sync_day_to_calendar()
	WudangPlayVerify._join()
	_gs.advance_day(1)


static func _give(did: String) -> void:
	_sm.dispatch_dailies(SID)
	_sm.get_state(SID)["dailies_today"] = [did]
	_sm.get_state(SID)["dailies_done"] = []
	(_dir.get_story(SID)["daily_failed"] as Dictionary).erase(did)
	_dir._emit(SID, "test", {})


static func _stand(id: String) -> bool:
	for p in _dir.field.points_in(_router.current_region_id):
		if str(p["facility_id"]) == SectFieldDuty.ID_PREFIX + id:
			_player.set_pose(Vector3(p["pos"][0], p["pos"][1], p["pos"][2]), 3, 0)
			return true
	return false


static func _unread() -> void:
	_gs.knowledge_level = 1
	_gs.set_flag("prog_" + GameStateStore.STUDY_KEY, 0)


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[WDTIME_OK] %s %s" % [label, detail])
		else:
			print("[WDTIME_FAIL] %s FAILED %s" % [label, detail])
			failures.append(label)
	_bind(main_node)
	var hud: CuihuHUD = main_node.get("hud")

	# ---------- 1. 年历：一季三个月，写成农历的月和日
	var words := {[1, 1]: "四月初一", [1, 10]: "四月初十", [1, 11]: "四月十一", [1, 20]: "四月二十", [1, 21]: "四月廿一", [1, 30]: "四月三十", [1, 31]: "五月初一", [1, 90]: "六月三十", [2, 45]: "八月十五", [3, 68]: "腊月初八", [0, 1]: "正月初一"}
	var wrong := []
	for k: Array in words:
		var t := GameStateStore.date_text({"season_index": k[0], "day": k[1]})
		if t != words[k]:
			wrong.append("%s 写成 %s" % [words[k], t])
	check.call(wrong.is_empty(), "lunar_dates", str(wrong))
	_start()
	check.call(hud.date_label.text == "春 · 四月初二", "hud_date", hud.date_label.text)
	_gs.advance_day(360)
	check.call(int(_gs.world_calendar["year"]) == 2 and GameStateStore.date_text(_gs.world_calendar) == "四月初二", "year_has_360_days", _gs.get_calendar_text())

	# ---------- 2. 一月一回：差事、静坐、理功；静室总是坐到下个月初一，床铺总是一夜
	_start()
	var first := _sm.dispatch_dailies(SID).duplicate()
	_gs.advance_day(5)
	check.call(_sm.dispatch_dailies(SID) == first and _dir._undone_dailies(SID).size() == 3 and _dir._dailies_left(SID) == 2, "duties_wait_through_the_month")
	var mp0 := _gs.martial_points
	_dir.rest_one_day(SID, true)
	check.call(GameStateStore.date_text(_gs.world_calendar) == "五月初一" and _gs.martial_points == mp0, "idle_rest_teaches_nothing")
	check.call(_dir._undone_dailies(SID).is_empty() and _dir.provide_indicator(ENFORCER) == "！", "new_month_new_duties")
	_sm.dispatch_dailies(SID)
	_dir._finish_daily(SID, _sm.get_state(SID)["dailies_today"][0], "ok")
	mp0 = _gs.martial_points
	_dir.rest_one_day(SID, true, "disciple_dorm")
	check.call(GameStateStore.date_text(_gs.world_calendar) == "五月初二" and _gs.martial_points == mp0 and _dir._undone_dailies(SID).size() == 2 and _dir._dailies_left(SID) == 1, "bed_is_one_night")
	_dir.rest_one_day(SID, true)
	check.call(GameStateStore.date_text(_gs.world_calendar) == "六月初一" and _gs.martial_points == mp0 + 6, "working_month_rest_brings_points", "+%d" % (_gs.martial_points - mp0))
	_sm.dispatch_dailies(SID)
	_gs.advance_day(29)
	_dir.interact_facility("S05_wudang_dorm", "disciple_dorm")
	check.call(_dq.is_dialogue_open and WudangSectVerify._all_pages(_dq).contains("明天就是下个月") and GameStateStore.date_text(_gs.world_calendar) == "六月三十", "last_night_asks_first")
	_dq.close_dialogue()

	# ---------- 3. 从拜师到出师：四月入门，每月两件差事都办完，冬月登册，大典下雪，办完就能出师
	_start()
	_gs.set_flag("wudang_morning_sparring_habit", true)
	(_dir.martial as MartialMeridianSystem).learned_internal_ranks["art_wudang_chunyang"] = 4
	var arc_date := ""
	var duties := 0
	var dates := []
	for month in range(1, 13):
		if _dir.can_sign_up(SID):
			arc_date = GameStateStore.date_text(_gs.world_calendar)
			break
		for id in _sm.dispatch_dailies(SID):
			duties += int(bool(_dir._finish_daily(SID, id, "best" if month % 2 == 1 else "ok")["ok"]))
		dates.append("%s 声望%d" % [GameStateStore.date_text(_gs.world_calendar), _sm.get_renown(SID)])
		_dir.rest_one_day(SID, true)
	print("[WDTIME] ", " / ".join(dates))
	check.call(arc_date == "冬月初一" and duties == 14, "ceremony_opens_in_the_eleventh_month", "%s，办了 %d 件差事" % [arc_date, duties])
	_dir.start_arc(SID)
	check.call(_dir._rest_days(SID) == 1 and not _dir._can_seclude(SID) and _dir.facility_prompt(MT, "meditation_room", "").contains("明日"), "ceremony_nights_are_single")
	_dir.rest_one_day(SID, true)
	check.call(_dir.check_cond(SID + ":arc_day"), "ceremony_opens_after_one_night")
	_dir.open_arena(SID, "attack")
	for bout in range(3):
		_dir.record_bout(SID, true)
	check.call(int(_dir.get_story(SID)["arc_stage"]) == SectStoryDirector.ARC_VERDICT, "three_bouts_in_one_morning")
	_dir.resolve_verdict(SID, "catch")
	_sm.try_promote(SID)
	check.call(_sm.check_graduation(SID)["ok"] and GameStateStore.month_of(_gs.world_calendar) == 11, "graduation_right_after_the_ceremony", str(_sm.check_graduation(SID)))
	(_dir.martial as MartialMeridianSystem).learned_internal_ranks["art_wudang_chunyang"] = 3
	_router.travel_to(MT, "from_mountain_gate", true)
	_dir._emit(SID, "test", {})
	check.call(_sm.check_graduation(SID)["reason"] == "art_too_low", "graduation_waits_for_the_heart_art")
	# 来晚了，四月才登册：大典那几日照样下雪，办完雪就停
	_start()
	_router.travel_to(MT, "from_mountain_gate", true)
	_sm.grant_renown(SID, 60)
	_sm.try_promote(SID)
	WudangSectVerify._old_hand(_sm)
	var sky := [_atmo.current_season]
	_dir.start_arc(SID)
	sky.append(_atmo.current_season)
	_dir.rest_one_day(SID)
	_dir.open_arena(SID, "attack")
	for bout in range(3):
		_dir.record_bout(SID, true)
	sky.append(_atmo.current_season)
	_dir.resolve_verdict(SID, "catch")
	sky.append(_atmo.current_season)
	_dir.rest_one_day(SID, true)
	_router.travel_to(MT, "from_mountain_gate", true)
	sky.append(_atmo.current_season)
	check.call(sky == [AtmosphereSystem.Season.SPRING, AtmosphereSystem.Season.WINTER, AtmosphereSystem.Season.WINTER, AtmosphereSystem.Season.WINTER, AtmosphereSystem.Season.SUMMER], "ceremony_always_snows", str(sky))

	# ---------- 4. 闭关：这个月没办差才行，挑一门升一重，不花武学点；办过差、办砸过、在床上都不行，到六重为止
	_start()
	var ms: MartialMeridianSystem = _dir.martial
	ms.reset_to_starter_state(false)
	ms.learn("art_wudang_chunyang")
	mp0 = _gs.martial_points
	_dir.interact_facility(MT, "meditation_room")
	WudangSectVerify._advance_to_choices(_dq)
	WudangPlayVerify._choose("闭关参悟")
	_dq.close_dialogue()
	await WudangPlayVerify._frames(3)
	WudangSectVerify._advance_to_choices(_dq)
	var listed := WudangSectVerify._find_choice(_dq, "武当纯阳功（一重升二重）") >= 0
	WudangPlayVerify._choose("武当纯阳功")
	_dq.close_dialogue()
	await WudangPlayVerify._frames(3)
	check.call(listed and ms.get_internal_rank("art_wudang_chunyang") == 2 and _gs.martial_points == mp0 and GameStateStore.date_text(_gs.world_calendar) == "五月初一", "seclusion_raises_one_art", "%d 重 %s" % [ms.get_internal_rank("art_wudang_chunyang"), GameStateStore.date_text(_gs.world_calendar)])
	check.call(_dq._toast_queue.any(func(t: String) -> bool: return t.contains("升到第二重，经脉点 +")), "seclusion_tells_meridian_points", str(_dq._toast_queue))
	ms.learned_internal_ranks["art_wudang_chunyang"] = 6
	check.call(not _dir._seclude_arts(SID).has("art_wudang_chunyang") and not _dir.rest_one_day(SID, true, "", "art_wudang_chunyang") and not _dir._can_seclude(SID, "disciple_dorm"), "seclusion_stops_at_six")
	ms.learned_internal_ranks["art_wudang_chunyang"] = 1
	var open_before := _dir._can_seclude(SID)
	_dir._finish_daily(SID, _sm.dispatch_dailies(SID)[0], "ok")
	var after_duty := _dir._can_seclude(SID)
	_dir.rest_one_day(SID, true)
	_dir._finish_daily(SID, _sm.dispatch_dailies(SID)[0], "fail")
	check.call(open_before and not after_duty and not _dir._can_seclude(SID), "duty_or_seclusion_not_both")
	# 4b. 读经：和闭关二选一，过一个月，涨学识；抄经也涨。和书院诵读记在同一处
	_start()
	_unread()
	_dir.interact_facility(MT, "meditation_room")
	WudangSectVerify._advance_to_choices(_dq)
	var both := WudangSectVerify._find_choice(_dq, "读一个月的经") >= 0 and WudangSectVerify._find_choice(_dq, "闭关参悟") >= 0
	mp0 = _gs.martial_points
	var ranks := JSON.stringify([ms.learned_internal_ranks, ms.learned_skill_ranks])
	_gs.advance_knowledge_progressive(GameStateStore.STUDY_KEY, 1) # 先在书院读过一次
	WudangPlayVerify._choose("读一个月的经")
	_dq.close_dialogue()
	await WudangPlayVerify._frames(3)
	check.call(both and _gs.knowledge_level == 3 and _gs.get_progressive_count(GameStateStore.STUDY_KEY) == 1 and GameStateStore.date_text(_gs.world_calendar) == "五月初一" and _gs.martial_points == mp0 and JSON.stringify([ms.learned_internal_ranks, ms.learned_skill_ranks]) == ranks, "reading_raises_knowledge_only", "学识 %d" % _gs.knowledge_level)
	check.call(_dq._toast_queue.has("学识升到 3"), "reading_says_so", str(_dq._toast_queue))
	_give("wd_scripture_copy")
	var copied := _dir._finish_daily(SID, "wd_scripture_copy", "ok")
	check.call(_gs.knowledge_level == 3 and _gs.get_progressive_count(GameStateStore.STUDY_KEY) == 3 and str(copied["gain"]).ends_with("学识进度 3/4") and not _dir._can_read(SID) and not _dir.rest_one_day(SID, true, "", SectStoryDirector.READ), "copying_counts_and_blocks_reading", str(copied["gain"]))
	_dir.rest_one_day(SID, true)
	_give("wd_scripture_copy")
	var botched := _dir._finish_daily(SID, "wd_scripture_copy", "fail")
	check.call(_gs.get_progressive_count(GameStateStore.STUDY_KEY) == 3 and not str(botched.get("gain", "")).contains("学识"), "botched_copy_teaches_nothing")
	_dir.rest_one_day(SID, true)
	_gs.knowledge_level = 10
	_give("wd_scripture_copy")
	check.call(not _dir._can_read(SID) and not _dir._can_read(SID, "disciple_dorm") and not str(_dir._finish_daily(SID, "wd_scripture_copy", "ok")["gain"]).contains("学识"), "nothing_left_to_read_at_ten")
	_unread()
	_gs.knowledge_level = 9
	_gs.set_flag("prog_" + GameStateStore.STUDY_KEY, 8)
	_dir.rest_one_day(SID, true)
	_give("wd_scripture_copy")
	check.call(str(_dir._finish_daily(SID, "wd_scripture_copy", "ok")["gain"]).ends_with("学识升到 10") and _gs.knowledge_level == 10, "last_level_is_still_announced")
	# 夜里先演一段戏，演完接着读，经不白读；书院读过的次数经得起存读档
	_start()
	_unread()
	_gs.advance_knowledge_progressive(GameStateStore.STUDY_KEY, 1)
	_gs.global_flags = JSON.parse_string(JSON.stringify(_gs.global_flags))
	_gs.advance_day(_sm.month_start(3) - _sm.current_day) # 七月起夜里有戏
	_gs.set_flag("wudang_morning_sparring_habit", true)
	var real_player := _dir.scene_player
	var shown := []
	_dir.scene_player = func(scene: String) -> bool:
		shown.append(scene)
		return true
	var slept_from := _sm.current_day
	_dir.rest_one_day(SID, true, "", SectStoryDirector.READ)
	var waits := _sm.current_day == slept_from and _gs.knowledge_level == 1
	_dir.handle_action("sect:side_done:wudang:night")
	_dir.handle_action("sect:side_rest:wudang")
	await WudangPlayVerify._frames(4)
	_dir.scene_player = real_player
	check.call(shown.size() == 1 and waits and _sm.current_day > slept_from and _gs.knowledge_level == 3 and _gs.get_progressive_count(GameStateStore.STUDY_KEY) == 1, "reading_resumes_after_a_night_scene", "%s %s 学识 %d" % [shown, waits, _gs.knowledge_level])
	_start()
	# 什么时候能读：办砸了、思过、大典那几日不行；出师以后行；没有武功可参悟也能读
	_unread()
	var st4 := _sm.get_state(SID)
	var free_month := _dir._can_read(SID)
	st4["confined_until"] = _sm.current_day + 5
	var shut := _dir._can_read(SID)
	st4["confined_until"] = 0
	_dir.get_story(SID)["arc_stage"] = SectStoryDirector.ARC_ARENA
	var at_ceremony := _dir._can_read(SID)
	_dir.get_story(SID)["arc_stage"] = SectStoryDirector.ARC_NONE
	st4["status"] = SectManager.STATUS_GRADUATED
	var grad_day := _sm.current_day
	_dir.rest_one_day(SID, true, "", SectStoryDirector.READ)
	var after_grad := _gs.knowledge_level == 3 and _sm.current_day > grad_day
	st4["status"] = SectManager.STATUS_MEMBER
	ms.learned_internal_ranks.clear()
	ms.learned_skill_ranks.clear()
	_dir.interact_facility(MT, "meditation_room")
	WudangSectVerify._advance_to_choices(_dq)
	var only_read := WudangSectVerify._find_choice(_dq, "读一个月的经") >= 0 and WudangSectVerify._find_choice(_dq, "闭关参悟") < 0
	_dq.close_dialogue()
	_give("wd_scripture_copy")
	_dir._finish_daily(SID, "wd_scripture_copy", "fail")
	check.call([free_month, shut, at_ceremony, after_grad, only_read, _dir._can_read(SID)] == [true, false, false, true, true, false], "when_reading_is_open", str([free_month, shut, at_ceremony, after_grad, only_read]))
	# 一路打到大典学识大约几级：每月办摆在头里的两件，中间腾不腾一个月读经
	var levels := {}
	for reads in range(3):
		for n in range(8):
			_start()
			_unread()
			_sm.get_state(SID)["renown"] = 20.0 # 头一个月就能到
			for month in range(7):
				if month in [2, 5].slice(0, reads):
					_gs.advance_knowledge_progressive(GameStateStore.STUDY_KEY, int(_dir.content[SID]["rest"]["read"]["study"]))
				else:
					var offers := _sm.dispatch_dailies(SID)
					for k in range(2):
						_sm.complete_daily(SID, offers[(k + n) % offers.size()])
				_gs.advance_day(30)
			var lv := _gs.knowledge_level
			levels["%d 次读经" % reads] = levels.get("%d 次读经" % reads, []) + [lv]
	check.call(levels["0 次读经"].max() <= 3 and levels["1 次读经"].min() >= 3 and levels["2 次读经"].min() >= 4 and levels["2 次读经"].max() <= 5, "knowledge_by_the_ceremony", str(levels))
	_start()
	ms.reset_to_starter_state(false)
	for art: String in ["wudang_fist", "taiyi_sword", "liuyun_sword", "liangyi_sword", "cotton_palm", "heyun_step"]:
		ms.learn(art)
	_dir.rest_one_day(SID, true)
	_dir._seclude_menu(SID, 0)
	WudangSectVerify._advance_to_choices(_dq)
	var page_one := _dq.active_dialogue_choices.map(func(c: Dictionary) -> String: return str(c["label"]))
	_dq.close_dialogue()
	_dir._seclude_menu(SID, 1)
	WudangSectVerify._advance_to_choices(_dq)
	var page_two := _dq.active_dialogue_choices.map(func(c: Dictionary) -> String: return str(c["label"]))
	_dq.close_dialogue()
	check.call(page_one.size() == 7 and page_two.size() >= 3 and page_one[0] != page_two[0], "many_arts_turn_pages", str(page_two))

	# ---------- 5. 山上换季：进图、过日子都跟着年历；别处和屋里不动
	_start()
	var season := []
	var said := ""
	for i in range(12):
		_router.travel_to("T01_watertown_proto", "default", true)
		_gs.world_calendar["season_index"] = i / 3
		_gs.world_calendar["day"] = i % 3 * 30 + 1
		_sm.sync_day_to_calendar()
		var away := _atmo.current_season
		_router.travel_to(MT, "from_mountain_gate", true)
		season.append(_atmo.current_season)
		said += hud.date_label.text.left(1) if away == AtmosphereSystem.Season.SUMMER else "？"
	var S := AtmosphereSystem.Season
	check.call(season == [S.WINTER, S.SPRING, S.SPRING, S.SPRING, S.SUMMER, S.SUMMER, S.SUMMER, S.AUTUMN, S.AUTUMN, S.AUTUMN, S.WINTER, S.WINTER] and said == "冬春春春夏夏夏秋秋秋冬冬", "mountain_follows_the_calendar", "%s %s" % [season, said])
	_gs.world_calendar.merge({"year": 1, "season_index": 3, "day": 90}, true) # 腊月三十过年
	var new_year := []
	for days in [1, 29, 1]:
		_gs.advance_day(days)
		new_year.append("%d %s" % [_gs.world_calendar["year"], hud.date_label.text])
	check.call(new_year == ["2 冬 · 正月初一", "2 冬 · 正月三十", "2 春 · 二月初一"], "spring_comes_in_the_second_month", str(new_year))
	_start()
	_router.travel_to(WILD, "from_yard", true)
	_gs.world_calendar["season_index"] = 2
	_gs.world_calendar["day"] = 25
	_sm.sync_day_to_calendar()
	_dir.rest_one_day(SID, true)
	check.call(_atmo.current_season == S.AUTUMN and hud.date_label.text == "秋 · 八月初一", "season_turns_while_standing_there", hud.date_label.text)
	_router.travel_to("S05_wudang_dorm", "from_yard", true)
	check.call(_atmo.current_season == S.SUMMER, "rooms_keep_their_own_light")

	# ---------- 6. 旧存档：版本 2 一天一轮差事，版本 3 一旬一轮。过了几轮就算几个月，年历往后拨到对得上的月份
	for row: Array in [
		[2, "刚入门两天", 2, 32.0, 0, "六月"], [2, "声望够了大典没办", 6, 60.0, 0, "冬月"], [2, "大典办完了", 12, 70.0, 2, "腊月"],
		[3, "刚过一旬", 1, 24.0, 0, "五月"], [3, "过了五旬", 5, 45.0, 0, "九月"], [3, "过了八旬", 8, 60.0, 0, "冬月"], [3, "大典打到一半", 9, 62.0, 1, "冬月"], [3, "大典办完了", 10, 70.0, 2, "腊月"]]:
		var ver: int = row[0]
		var turn := 1 if ver == 2 else 10
		var tag := "%d_%s" % [ver, row[1]]
		WudangPlayVerify._fresh()
		# 版本 2 的夏天第 20 天是第 50 天；版本 3 从四月初一起
		var joined := 50 - int(row[2]) if ver == 2 else 91
		var was := 50 if ver == 2 else 91 + int(row[2]) * 10
		_gs.world_calendar = {"year": 1, "season_index": 1 + (was - 91) / 90 if ver == 3 else 1, "day": 20 if ver == 2 else (was - 1) % 90 + 1, "shichen_index": 4}
		_sm.sync_day_to_calendar()
		var ok_sm := _sm.import_state(JSON.parse_string(JSON.stringify({"schema_version": ver, "current_day": was, "states": {SID: {
			"status": "member", "rank": "true_disciple" if row[4] == 2 else "inner", "trial_passed": true, "renown": row[3], "joined_day": joined, "dispatch_day": was,
			"dailies_today": [PATROL, WATER], "dailies_done": [PATROL], "arc_started": row[4] > 0, "arc_resolved": row[4] == 2, "fortune": "prosper" if row[4] == 2 else "neutral",
			"confined_until": was + 2, "suspensions": {"alchemy_room": was + 17}}}})))
		var ok_dir := _dir.import_state(JSON.parse_string(JSON.stringify({"schema_version": 1, "clock": ver - 1, "story": {SID: {"arc_rev": SectStoryDirector.ARC_REV, "arc_stage": 2 if row[4] == 1 else 0,
			"arc_day": was - 1, "chore_day": {"wd_herb_sorting": was}, "daily_failed": {"wd_gate_duty": was - turn}, "grad_retry_day": was + 3, "free_pill_day": was, "xun_event_day": was, "xun_seen": ["letter"]}}})))
		var st := _sm.get_state(SID)
		var story := _dir.get_story(SID)
		var today := _sm.current_day
		var date := GameStateStore.date_text(_gs.world_calendar)
		check.call(ok_sm and ok_dir and today == SectManager.calendar_to_day(_gs.world_calendar) and date.begins_with(row[5]), "old_save_date_%s" % tag, date)
		check.call(_sm.in_this_month(int(st["dispatch_day"])) and (st["dailies_done"] as Array) == [PATROL], "old_save_progress_kept_%s" % tag, "入门 %d 个月" % _sm.months_since_join(SID))
		check.call(int(st["confined_until"]) == _sm.month_start(1) and int(st["suspensions"]["alchemy_room"]) == _sm.month_start(2), "old_save_penalties_%s" % tag, str(st["suspensions"]))
		check.call(int(story["arc_day"]) == today - 1 and _dir._chore_done_today(SID, "wd_herb_sorting") and not _dir._daily_failed_today(SID, "wd_gate_duty") and int(story["grad_retry_day"]) == _sm.month_start() and _dir._this_month(int(story["free_pill_day"])) and _dir._this_month(int(story["month_event_day"])) and story["events_seen"] == ["letter"], "old_story_stamps_%s" % tag, str(story["daily_failed"]))
		st["confined_until"] = 0
		_sm.try_promote(SID)
		if row[4] == 2:
			ms.learn("art_wudang_chunyang")
			ms.learned_internal_ranks["art_wudang_chunyang"] = 4
			check.call(_sm.check_graduation(SID)["ok"], "old_save_can_graduate_at_once_%s" % tag, str(_sm.check_graduation(SID)))
		elif float(row[3]) >= 60.0:
			check.call(_sm.can_trigger_arc(SID)["ok"], "old_save_can_sign_up_at_once_%s" % tag, str(_sm.can_trigger_arc(SID)))
		# 换算只做一次：再存再读，日子不动
		var kept := [_sm.export_state().duplicate(true), _dir.export_state().duplicate(true)]
		_sm.import_state(JSON.parse_string(JSON.stringify(kept[0])))
		_dir.import_state(JSON.parse_string(JSON.stringify(kept[1])))
		check.call(JSON.stringify(_sm.export_state()) == JSON.stringify(kept[0]) and JSON.stringify(_dir.export_state()) == JSON.stringify(kept[1]) and GameStateStore.date_text(_gs.world_calendar) == date, "converted_once_%s" % tag)

	# 6b. 按旬的存档，拜师那一旬里已经睡过一夜：不能又当成刚拜师。已出师、已叛师的照样读得进来
	for status: String in ["member", "graduated", "betrayed"]:
		WudangPlayVerify._fresh()
		_gs.world_calendar = {"year": 1, "season_index": 1, "day": 5, "shichen_index": 4}
		_sm.sync_day_to_calendar()
		var read_ok := _sm.import_state(JSON.parse_string(JSON.stringify({"schema_version": 3, "current_day": 95, "states": {SID: {
			"status": status, "rank": "outer" if status == "member" else "true_disciple", "trial_passed": true, "renown": 10.0 if status == "member" else 70.0, "joined_day": 91, "dispatch_day": -1,
			"arc_started": status != "member", "arc_resolved": status != "member"}}})))
		read_ok = read_ok and _dir.import_state({"schema_version": 1, "clock": 2, "story": {SID: {"arc_rev": SectStoryDirector.ARC_REV}}})
		_router.travel_to(MT, "from_mountain_gate", true)
		_dir.refresh_day_guide()
		var fits: bool = _sm.get_state(SID)["status"] == status
		if status == "member":
			fits = fits and int(_sm.get_state(SID)["joined_day"]) < _sm.current_day and _sm.months_since_join(SID) == 0 and _dir.check_cond(SID + ":rested") and _dir._rest_days(SID) == _sm.month_start() - _sm.current_day
		check.call(read_ok and fits, "old_save_%s_after_first_night" % status, str(_sm.get_state(SID)["joined_day"]))

	# 6c. 月底最后一天去静坐，过的也是一个月，理功的武学点照给
	_start()
	_dir._finish_daily(SID, _sm.dispatch_dailies(SID)[0], "ok")
	_gs.advance_day(_sm.month_start() - _sm.current_day - 1)
	var mp_was := _gs.martial_points
	var eve := _sm.month_start() - _sm.current_day
	_dir.rest_one_day(SID, true)
	check.call(eve == 1 and _gs.martial_points > mp_was, "last_day_of_month_still_counts", "%d -> %d" % [mp_was, _gs.martial_points])

	# ---------- 7. 要走动的差事，去的每一处都站得住人，人不站在水里，也不挨着野兽、出口和会搭话的人
	_start()
	var saves: SaveManager = main_node.get("save_manager")
	var bad := []
	var walks := []
	for did: String in _dir.content[SID]["dailies"]:
		var cfg := _dir.field.cfg(SID, did)
		check.call(cfg.is_empty() != _sm.get_sect(SID).get_daily(did).walk, "walk_flag_matches_%s" % did)
		if cfg.is_empty():
			continue
		walks.append(did)
		var rid := str(cfg["region"])
		_router.travel_to(rid, "from_yard" if rid == WILD else "from_mountain_gate", true)
		var spots := []
		var dc: Dictionary = _dir.content[SID]["dailies"][did]
		for group: Array in cfg["points"]:
			for p: Dictionary in group:
				spots.append([p["name"], p["pos"], [p["actor"]] if p.has("actor") else []])
		for ev: Dictionary in (dc["scenes"] as Array) + (dc.get("followups", []) as Array):
			spots.append([ev["name"], ev["pos"], ev.get("actors", [])])
		for sp: Array in spots:
			var at := Vector2(sp[1][0], sp[1][1])
			var g := _dir.field._ground(sp[1])
			var pos := Vector3(g[0], g[1], g[2])
			_player.set_pose(pos, 3, 0)
			if pos.y < -100.0 or not saves.can_stand_at(pos) or rid == WILD and WildGround.off_walk(at) > 0.05:
				bad.append("%s 站不住" % sp[0])
			for a: Dictionary in sp[2]:
				var ap := Vector2(a["pos"][0], a["pos"][1])
				if ap.distance_to(at) > 1.6 or ap.distance_to(at) < 0.7:
					bad.append("%s 的人离得不对 %.2f" % [sp[0], ap.distance_to(at)])
				if rid == MT: # 前山的人：脚下有地，不嵌在墙和石柱里，也不和搭话的人叠着
					var ag := _dir.field._beside_road(a["pos"], sp[1])
					var stood := Vector3(ag[0], ag[1], ag[2])
					if Vector2(stood.x, stood.z).distance_to(ap) > 0.01 or stood.y < -100.0 or absf(stood.y - pos.y) > 0.6 or not saves.can_stand_at(stood):
						bad.append("%s 的人站不住 %s" % [sp[0], stood])
					for e: Dictionary in _dq.active_npc_entries:
						if ap.distance_to(Vector2((e["node"] as Node3D).position.x, (e["node"] as Node3D).position.z)) < 0.7:
							bad.append("%s 的人叠着%s" % [sp[0], e["data"]["name"]])
				if rid == WILD and (WildGround.off_walk(ap) > 0.6 or WildGround.water_at(ap).x < 0.1):
					bad.append("%s 的人站到路外了 %.2f" % [sp[0], WildGround.off_walk(ap)])
			for e: Dictionary in _router.get_region_data(rid).get("encounter_triggers", []):
				if at.distance_to(Vector2(e["pos"][0], e["pos"][2])) < float(e["trigger_radius"]) + 0.8:
					bad.append("%s 离%s太近" % [sp[0], e["display_name"]])
			for e: Dictionary in _router.get_region_data(rid).get("portals", []):
				if bool(e.get("auto", false)) and at.distance_to(Vector2(e["trigger_pos"][0], e["trigger_pos"][2])) < 1.5:
					bad.append("%s 离出口太近" % sp[0])
			for e: Dictionary in _dq.active_npc_entries:
				if at.distance_to(Vector2((e["node"] as Node3D).position.x, (e["node"] as Node3D).position.z)) < 1.4:
					bad.append("%s 挨着%s" % [sp[0], e["data"]["name"]])
	check.call(bad.is_empty() and walks.size() == 5, "every_spot_is_reachable", str(bad))

	# ---------- 7b. 新加的三件从头走到尾：每个情景都碰得上，每一处都走到过，回了话才算办完
	for did: String in ["wd_welcome_guest", "wd_send_medicine", "wd_herb_gather"]:
		var dc: Dictionary = _dir.content[SID]["dailies"][did]
		var cfg := _dir.field.cfg(SID, did)
		var visited := {}
		var met := {}
		var host: String = WudangPlayVerify.GATE if dc["npc"] == "gatekeeper" else STEWARD
		for n in range(6):
			_start()
			_sm.get_state(SID)["scene_seed"] = n
			_gs.advance_day(30 * n)
			_give(did)
			_dq.open_dialogue_for_npc(host)
			WudangPlayVerify._choose(_sm.get_sect(SID).get_daily(did).label)
			WudangPlayVerify._choose(str(cfg["accept"]))
			_dq.close_dialogue()
			var f := _dir.field.state(SID)
			var rid := str(cfg["region"])
			_router.travel_to(rid, "from_yard" if rid == WILD else "from_mountain_gate", true)
			for id: String in f.get("points", []):
				if _stand(id) and _dq.try_interact_nearby(true) and WudangSectVerify._all_pages(_dq) .contains(str(_dir.field.point(SID, did, id)["look"])):
					visited[id] = true
				_dq.close_dialogue()
			var ev := _dir.field.open_event(SID)
			if _stand(SectFieldDuty.EVENT_ID) and _dq.try_interact_nearby(true):
				WudangPlayVerify._choose(str(ev["options"][0]["label"]))
				met[ev["id"]] = true
			_dq.close_dialogue()
			var ren := _sm.get_renown(SID)
			_dq.open_dialogue_for_npc(host)
			WudangPlayVerify._choose("回话：")
			WudangPlayVerify._choose(str(cfg["report_label"]))
			_dq.close_dialogue()
			check.call(_sm.get_renown(SID) > ren and (_sm.get_state(SID)["dailies_done"] as Array).has(did) and _dir.field.state(SID).is_empty(), "%s_%d_done" % [did, n], str(ev.get("id", "")))
		check.call(met.size() == (dc["scenes"] as Array).size() and visited.size() >= 4, "%s_scenes_all_come_up" % did, "%s %s" % [met.keys(), visited.keys()])

	# ---------- 7c. 以前怎么收的场，隔月接着往下说：没那样办过就没有，当月不接，每段只演一回，存读档不丢
	for did: String in _dir.content[SID]["dailies"]:
		for fu: Dictionary in _dir._followups(SID, did):
			_start()
			var from := str(fu["follows"][0]).split(":")
			var other := "ok" if str(fu["follows"][1]) != "ok" else "best"
			var plain: bool = not _dir.daily_scene(SID, did).has("follows")
			var scenes: Array = _dir.content[SID]["dailies"][from[0]]["scenes"]
			_sm.get_state(SID)["scene_seed"] = scenes.find_custom(func(x: Dictionary) -> bool: return str(x.get("id", "")) == from[1])
			var story := _dir.get_story(SID)
			_give(from[0])
			_dir._finish_daily(SID, from[0], str(fu["follows"][1]))
			plain = plain and not _dir.daily_scene(SID, did).has("follows")
			_gs.advance_day(30)
			_dir.import_state(JSON.parse_string(JSON.stringify(_dir.export_state())))
			story = _dir.get_story(SID)
			var came: bool = _dir.daily_scene(SID, did).get("id", "") == fu["id"]
			story["daily_picks"][str(fu["follows"][0])][0] = other
			plain = plain and not _dir.daily_scene(SID, did).has("follows")
			story["daily_picks"][str(fu["follows"][0])][0] = fu["follows"][1]
			_give(did)
			var turn := int((story["daily_seen"] as Dictionary).get(did, 0))
			_dir._finish_daily(SID, did, "best")
			_gs.advance_day(30)
			_dir.import_state(JSON.parse_string(JSON.stringify(_dir.export_state()))) # 演过的，读档回来也不再演
			story = _dir.get_story(SID)
			var next := _dir.daily_scene(SID, did)
			var normal: Array = _dir.content[SID]["dailies"][did]["scenes"]
			check.call(plain and came and next == normal[posmod(turn + int(_sm.get_state(SID)["scene_seed"]), normal.size())], "followup_%s" % fu["id"], "%s %s" % [plain, came])

	# ---------- 7d. 摆三件挑两件：总有一件要走动的；办够两件剩下的收起来；手上走着一件，不会被别的挤掉
	_start()
	var sat := []
	var sheet := []
	for month in range(24):
		var offers := _sm.dispatch_dailies(SID)
		if offers.size() != 3 or not offers.any(func(id: String) -> bool: return walks.has(id)):
			sat.append(offers)
		for id: String in offers:
			_dir._finish_daily(SID, id, "fail" if month % 3 == 0 else "ok")
		sheet.append((_sm.get_state(SID)["dailies_done"] as Array).size() if month % 3 != 0 else 2)
		if not _dir._undone_dailies(SID).is_empty() or _dir._dailies_left(SID) > 0:
			sat.append("没收干净")
		_gs.advance_day(30)
	check.call(sat.is_empty() and sheet.min() == 2 and sheet.max() == 2, "three_offers_two_duties", str(sat))
	_sm.dispatch_dailies(SID)
	_sm.get_state(SID)["dailies_today"] = [WATER, "wd_scripture_copy", "wd_gate_duty"]
	check.call(_dir.day_hint(MT).contains("任挑"), "guide_says_pick_any", _dir.day_hint(MT))
	_dir.field.start(SID, WATER)
	_dir._finish_daily(SID, "wd_gate_duty", "ok")
	check.call(_dir._undone_dailies(SID) == [WATER] and _dir.field.state(SID)["did"] == WATER and _sm.complete_daily(SID, "wd_nothing")["reason"] == "not_dispatched_today", "walking_duty_keeps_its_place", str(_dir._undone_dailies(SID)))

	# 没挑的那件，不能说成已经做完了；残留的走动差事，办够了就收起来
	_start()
	_sm.dispatch_dailies(SID)
	_sm.get_state(SID)["dailies_today"] = [WATER, "wd_alchemy_watch", "wd_gate_duty"]
	_dir.field.start(SID, WATER)
	_dir._finish_daily(SID, "wd_gate_duty", "ok")
	var spot := str(_dir.content[SID]["dailies"]["wd_alchemy_watch"]["facility"])
	_dir.interact_facility(MT, spot)
	var busy_said := _dq.toast_lbl.text
	_sm.complete_daily(SID, WATER)
	_dir.interact_facility(MT, spot)
	check.call(busy_said.contains("手上那件办完了再说") and _dq.toast_lbl.text.contains("办够了") and _dir.field.state(SID).is_empty(), "unpicked_duty_is_not_called_done", "%s / %s" % [busy_said, _dq.toast_lbl.text])

	# ---------- 7e. 没领差事，走到地方也不会自己冒出来（试玩 13）
	_start()
	_router.travel_to(MT, "from_mountain_gate", true)
	_dir.interact_facility(MT, "taiji_courtyard")
	check.call(_dq.toast_lbl.text.contains("宋明远") and not _dq.is_dialogue_open and _dir.day_hint(MT).contains("领差事") and not _sm.in_this_month(int(_sm.get_state(SID)["dispatch_day"])), "facility_never_hands_out_duties", _dq.toast_lbl.text)

	# ---------- 7f. 山上的闲人：四季、大典前后说的话不一样，接着搭话会换
	_start()
	var mute := []
	for npc: String in _dir.content[SID]["folk"]:
		var heard := {}
		for quarter in range(4):
			_gs.world_calendar["season_index"] = quarter
			var once := {}
			for k in range(3):
				_router.travel_to(str(_dq.npcs_by_id[npc]["region_id"]), "from_mountain_gate" if _dq.npcs_by_id[npc]["region_id"] == MT else "from_yard", true)
				if not _dq.is_npc_spawned(npc):
					mute.append(npc + " 不在")
				_dq.open_dialogue_for_npc(npc)
				once[WudangSectVerify._all_pages(_dq)] = true
				_dq.close_dialogue()
			heard.merge(once)
			if once.size() < 3:
				mute.append("%s 第 %d 季只会说 %d 句" % [npc, quarter, once.size()])
		if heard.size() < 6:
			mute.append("%s 一年到头 %d 句" % [npc, heard.size()])
		_dir._folk_turn[npc] = 0
		var before_ceremony: String = _dir._folk_lines(SID, _dir.content[SID]["folk"][npc])[0]["pages"][0]
		_dir.get_story(SID)["arc_stage"] = SectStoryDirector.ARC_ARENA
		var during: String = _dir._folk_lines(SID, _dir.content[SID]["folk"][npc])[0]["pages"][0]
		_dir.get_story(SID)["arc_stage"] = SectStoryDirector.ARC_NONE
		_dir.get_story(SID)["arc_stage"] = SectStoryDirector.ARC_ARENA # 四月补办的大典也下雪，只说冬天的话
		_gs.world_calendar["season_index"] = 1
		var said_in: Array = _dir._folk_lines(SID, _dir.content[SID]["folk"][npc]).filter(func(l: Dictionary) -> bool: return l.has("season")).map(func(l: Dictionary) -> int: return int(l["season"]))
		_dir.get_story(SID)["arc_stage"] = SectStoryDirector.ARC_NONE
		if said_in != [3]:
			mute.append("%s 大典下着雪还说别的季节 %s" % [npc, said_in])
		if before_ceremony == during:
			mute.append(npc + " 大典那几日没话说")
	check.call(mute.is_empty(), "everyone_on_the_mountain_talks", str(mute))
	_dir.provide_dialogue(str(_dir.content[SID]["folk"].keys()[0]))
	var turned: bool = not _dir._folk_turn.is_empty()
	_dir.import_state(JSON.parse_string(JSON.stringify(_dir.export_state())))
	check.call(turned and _dir._folk_turn.is_empty(), "talk_starts_over_after_loading")
	# 八个人逐个走过去：站的地方没被墙和家具占着，从哪面都穿不过去
	_start()
	var loose := []
	var bumped := 0
	for npc: String in _dir.content[SID]["folk"]:
		var home := str(_dq.npcs_by_id[npc]["region_id"])
		_router.travel_to(home, "from_mountain_gate" if home == MT else "from_yard", true)
		await WudangPlayVerify._frames(2)
		for e: Dictionary in _dq.active_npc_entries:
			if e["data"]["npc_id"] != npc:
				continue
			bumped += 1
			if not saves.can_stand_at((e["node"] as Node3D).global_position):
				loose.append(npc + " 嵌在东西里")
			loose.append_array(await SolidPersonVerify.ghosts(main_node, [e["node"]] as Array[Node3D]))
	check.call(bumped == 8 and loose.is_empty(), "talkers_are_solid", "%d %s" % [bumped, loose])

	# ---------- 8. 巡山：领命 → 天黑 → 三处牌子 → 路上的事 → 回话
	_start()
	var enc_seen := {}
	for n in range(5):
		_give(PATROL)
		_router.travel_to(MT, "from_mountain_gate", true)
		_dq.open_dialogue_for_npc(ENFORCER)
		WudangPlayVerify._choose("巡山")
		WudangPlayVerify._choose("提灯上后山")
		_dq.close_dialogue()
		var f := _dir.field.state(SID)
		check.call((f.get("points", []) as Array).size() == 3 and _atmo.is_dusk and _dir.provide_indicator(ENFORCER) != "？" and hud.shichen_label.text == "亥时" and hud.day_guide_label.text.contains("巡山 0/3"), "patrol_%d_sets_out_at_night" % n, hud.day_guide_label.text)
		_dq.open_dialogue_for_npc(ENFORCER)
		WudangPlayVerify._choose("巡山")
		check.call(WudangSectVerify._all_pages(_dq).contains("没巡完") and _dir._undone_dailies(SID).has(PATROL), "patrol_%d_cannot_be_reported_early" % n)
		_dq.close_dialogue()
		_router.travel_to(WILD, "from_yard", true)
		var props := _router.dynamic_trigger_root.get_node_or_null("FieldDutyProps")
		check.call(_atmo.is_dusk and props != null and props.get_children().filter(func(c: Node) -> bool: return c.is_in_group(SceneSign.GROUP)).size() == 3 and props.get_children().filter(func(c: Node) -> bool: return c is Label3D).size() == 4, "patrol_%d_signs_stand_in_the_dark" % n, "" if props == null else str(props.get_children()))
		var sunk := 0 if props == null else props.find_children("FieldActor*", "StaticBody3D", false, false).filter(func(a: Node3D) -> bool: return a.position.y < -20.0).size()
		check.call(sunk == 0 and _player.has_node("PatrolLantern"), "patrol_%d_people_on_the_ground_and_lantern_lit" % n)
		if n == 0: # 走到一半存读档，进度和天色都在
			var pt: String = f["points"][0]
			_stand(pt)
			var near := _router.get_nearby_region_point(_player.position)
			check.call(str(near.get("prompt", "")).contains("翻巡山牌") and _dq.try_interact_nearby(true) and _dq.is_dialogue_open, "patrol_point_opens_on_key", str(near))
			_dq.close_dialogue()
			var slot := _gs.export_save_slot("verify_field", null).to_dict()
			_dir.reset_story()
			_gs.import_save_slot(SaveSlotData.from_dict(JSON.parse_string(JSON.stringify(slot))), null)
			f = _dir.field.state(SID)
			check.call(f.get("seen", []) == [pt] and _dir.field.is_night(SID) and not _stand(pt), "patrol_survives_a_save", str(f))
		for id: String in f["points"]:
			if not (f["seen"] as Array).has(id):
				var there := _stand(id)
				await tree.physics_frame
				there = there and saves.can_stand_at(_player.position) # 牌子和人都立起来了，还站得下
				check.call(there and _dq.try_interact_nearby(true), "patrol_%d_%s" % [n, id])
				_dq.close_dialogue()
		var ev := _dir.field.open_event(SID)
		enc_seen[ev["id"]] = true
		check.call(_stand(SectFieldDuty.EVENT_ID) and _dq.try_interact_nearby(true), "patrol_%d_event_%s" % [n, ev["id"]])
		var opts: Array = ev["options"]
		WudangSectVerify._advance_to_choices(_dq)
		_dq.select_choice(0)
		if str(opts[0]["grade"]) == "battle":
			_dq.close_dialogue()
			await WudangPlayVerify._frames(3)
			check.call(WudangPlayVerify._in_battle(str(opts[0]["encounter"])), "patrol_thief_fights")
			await WudangPlayVerify._leave_battle(true)
			check.call(WudangSectVerify._all_pages(_dq).contains("毛贼丢下麻袋") and _router.current_region_id == WILD and _dir._undone_dailies(SID).has(PATROL), "patrol_thief_caught_but_not_reported")
		_dq.close_dialogue()
		check.call(_dir.field.is_ready(_dir.field.state(SID)) and _dir.field.points_in(WILD).is_empty() and hud.day_guide_label.text.contains("回话") and _dir.provide_indicator(ENFORCER) != "", "patrol_%d_ready_to_report" % n, hud.day_guide_label.text)
		_router.travel_to(MT, "from_wild", true)
		var ren := _sm.get_renown(SID)
		_dq.open_dialogue_for_npc(ENFORCER)
		WudangPlayVerify._choose("回话：巡山")
		WudangPlayVerify._choose("把路上的事")
		_dq.close_dialogue()
		check.call(_sm.get_renown(SID) > ren and (_sm.get_state(SID)["dailies_done"] as Array).has(PATROL) and _dir.field.state(SID).is_empty() and not _atmo.is_dusk and hud.shichen_label.text != "亥时" and not _player.has_node("PatrolLantern"), "patrol_%d_reported_and_dawn" % n, "声望 %d -> %d" % [ren, _sm.get_renown(SID)])
		_sm.get_state(SID)["renown"] = 30.0
		_dir.rest_one_day(SID, true)
	check.call(enc_seen.size() == 5, "five_patrols_five_stories", str(enc_seen.keys()))

	# ---------- 9. 打水：先打满两桶，路上的事有的要打完水才碰上
	enc_seen.clear()
	for n in range(4):
		_give(WATER)
		_router.travel_to(ALCHEMY, "from_yard", true)
		_dq.open_dialogue_for_npc(STEWARD)
		WudangPlayVerify._choose("丹泉取水")
		WudangPlayVerify._choose("挑上水桶")
		_dq.close_dialogue()
		_router.travel_to(WILD, "from_yard", true)
		var late := bool(_dir.daily_scene(SID, WATER).get("after", false))
		check.call(not _atmo.is_dusk and _dir.field.open_event(SID).is_empty() == late, "water_%d_by_day" % n)
		_stand("water")
		_dq.try_interact_nearby(true)
		_dq.close_dialogue()
		var ev := _dir.field.open_event(SID)
		enc_seen[ev["id"]] = true
		_stand(SectFieldDuty.EVENT_ID)
		_dq.try_interact_nearby(true)
		WudangSectVerify._advance_to_choices(_dq)
		_dq.select_choice(2) # 每桩的末一项都是办砸
		_dq.close_dialogue()
		_router.travel_to(ALCHEMY, "from_yard", true)
		_dq.open_dialogue_for_npc(STEWARD)
		WudangPlayVerify._choose("回话：丹泉取水")
		WudangPlayVerify._choose("把水桶放下")
		_dq.close_dialogue()
		check.call(_dir._daily_failed_today(SID, WATER) and _dir.field.state(SID).is_empty(), "water_%d_botched_counts_as_failed" % n, str(ev["id"]))
		_dir.rest_one_day(SID, true)
	check.call(enc_seen.size() == 4, "four_trips_four_stories", str(enc_seen.keys()))
	# 走到一半出了别的事：这一趟作废，天亮、灯笼收起来，下回派到同一件从头走
	for how: String in ["过了月", "思过", "叛门", "登册"]:
		_start()
		_router.travel_to(WILD, "from_yard", true)
		_give(PATROL)
		_dir.field.start(SID, PATROL)
		var half := _dir.field.state(SID)
		half["seen"] = (half["points"] as Array).duplicate()
		half["grade"] = "best"
		_dir._emit(SID, "test", {})
		var ready := _atmo.is_dusk and _player.has_node("PatrolLantern")
		match how:
			"过了月":
				_dir.rest_one_day(SID, true)
			"思过":
				_sm.report_deed("bully_weak")
			"叛门":
				_sm.betray(SID, "renounce")
			"登册":
				_sm.grant_renown(SID, 60)
				_sm.try_promote(SID)
				WudangSectVerify._old_hand(_sm)
				_dir.start_arc(SID)
				ready = ready and _atmo.is_dusk # 登册当晚还能接着巡完
				_dir.rest_one_day(SID, true)
		var over: bool = not _atmo.is_dusk and not _player.has_node("PatrolLantern") and _dir.field.points_in(WILD).is_empty() and (_dir.get_story(SID)["field"] as Dictionary).is_empty()
		if how == "过了月":
			_gs.advance_day(30)
			_give(PATROL)
			over = over and _dir.field.state(SID).is_empty() and not _atmo.is_dusk and _dir.field.start(SID, PATROL) and (_dir.field.state(SID)["seen"] as Array).is_empty()
		check.call(ready and over, "patrol_dropped_by_%s" % how)
	# 拜师当晚领了巡山却去睡了：醒来是白天，差事还在，能重新领命
	WudangPlayVerify._fresh()
	_gs.world_calendar = {"year": 1, "season_index": 1, "day": 1, "shichen_index": 4}
	_sm.sync_day_to_calendar()
	WudangPlayVerify._join()
	_router.travel_to(MT, "from_mountain_gate", true)
	_give(PATROL)
	_dir.field.start(SID, PATROL)
	var was_dark := _atmo.is_dusk
	_dir.rest_one_day(SID, true)
	check.call(was_dark and _gs.world_calendar["day"] == 2 and not _atmo.is_dusk and not _player.has_node("PatrolLantern") and hud.shichen_label.text == "辰时" and _dir._undone_dailies(SID).has(PATROL) and _dir.field.start(SID, PATROL), "first_night_ends_the_patrol")
	# 毛贼打输了：照样能回话，算办砸
	_start()
	_give(PATROL)
	_dir.get_story(SID)["daily_seen"][PATROL] = posmod(-int(_sm.get_state(SID)["scene_seed"]), 5)
	_dir.field.start(SID, PATROL)
	_router.travel_to(WILD, "from_yard", true)
	_stand(SectFieldDuty.EVENT_ID)
	_dq.try_interact_nearby(true)
	WudangPlayVerify._choose("拔剑拿人")
	_dq.close_dialogue()
	await WudangPlayVerify._frames(3)
	var fought := WudangPlayVerify._in_battle("wudang_night_thief")
	await WudangPlayVerify._leave_battle(false)
	_dq.close_dialogue()
	check.call(fought and str(_dir.field.state(SID).get("grade", "")) == "fail" and _atmo.is_dusk and _player.has_node("PatrolLantern") and _router.current_region_id == WILD, "lost_fight_still_goes_on", str(_dir.field.state(SID)))
	# 拜师当天的旧档：头一夜还在；大典中途的旧档：歇一夜就能接上
	for row: Array in [["刚拜师", {"arc_stage": 0}, 0], ["改版前查案", {"arc_stage": 1, "arc_day": 48}, 5], ["打到第二场", {"arc_stage": 2, "arc_rev": SectStoryDirector.ARC_REV, "arc_stance": "attack", "arena_bout": 1, "arena_wins": 1, "arc_day": 48, "arena_last_day": 50}, 5]]:
		WudangPlayVerify._fresh()
		_gs.world_calendar = {"year": 1, "season_index": 1, "day": 20, "shichen_index": 4}
		var stage := int(row[1]["arc_stage"])
		_sm.import_state(JSON.parse_string(JSON.stringify({"schema_version": 2, "current_day": 50, "states": {SID: {"status": "member", "rank": "inner" if stage > 0 else "outer", "trial_passed": true,
			"renown": 60.0 if stage > 0 else 32.0, "joined_day": 50 - int(row[2]), "arc_started": stage > 0}}})))
		_dir.import_state(JSON.parse_string(JSON.stringify({"schema_version": 1, "story": {SID: row[1]}})))
		var before := [_dir.check_cond(SID + ":rested"), _dir.check_cond(SID + ":arc_day"), _dir.can_fight_today(SID), _dir._rest_days(SID)]
		_dir.rest_one_day(SID, true)
		var after := [_dir.check_cond(SID + ":rested"), _dir.check_cond(SID + ":arc_day"), _dir.can_fight_today(SID)]
		var want: Array = {"刚拜师": [[false, false, false, 1], [true, false, false]], "改版前查案": [[true, false, false, 1], [true, true, false]], "打到第二场": [[true, false, true, 1], [true, false, true]]}[row[0]]
		check.call([before, after] == want, "old_save_picks_up_%s" % row[0], str([before, after]))
	# 真的存读档：巡山的夜和平常的白天来回读，天色、灯笼、季节都跟着存档走
	_start()
	saves.save_dir = "user://saves_wudang_time"
	_router.travel_to(WILD, "from_yard", true)
	_atmo.set_season(S.SUMMER, true) # 改季节以前的旧存档，四月记的是夏天，读回来要变成春天
	var day_ok := saves.save_slot("slot_1")
	_gs.advance_day(90)
	_give(PATROL)
	_dir.field.start(SID, PATROL)
	var night_ok := saves.save_slot("slot_2")
	var looks := []
	for slot_id: String in ["slot_1", "slot_2", "slot_1"]:
		var got := saves.load_slot(slot_id, true)
		looks.append([got, _atmo.is_dusk, _player.has_node("PatrolLantern"), _atmo.current_season])
	check.call(day_ok and night_ok and looks == [["ok", false, false, S.SPRING], ["ok", true, true, S.SUMMER], ["ok", false, false, S.SPRING]], "loading_brings_back_the_right_sky", str(looks))
	# 过了这个月没办完就作废，天也亮回来
	_give(PATROL)
	_router.travel_to(MT, "from_mountain_gate", true)
	_dir.field.start(SID, PATROL)
	var dark := _atmo.is_dusk
	_dir.rest_one_day(SID, true)
	check.call(dark and _dir.field.state(SID).is_empty() and not _atmo.is_dusk, "unfinished_patrol_lapses")

	# ---------- 10. 同门小事：一月一桩，节令对得上，见过不再来
	_start()
	check.call(_dir.month_events.current(SID).is_empty(), "first_month_is_quiet")
	var seen := []
	var when := {}
	var empty := 0
	var silent := []
	for i in range(36):
		_gs.advance_day(30)
		var ev := _dir.month_events.current(SID)
		if ev.is_empty():
			empty += 1
			continue
		if seen.has(ev["id"]):
			failures.append("repeat " + str(ev["id"]))
		seen.append(ev["id"])
		when[ev["id"]] = GameStateStore.date_text(_gs.world_calendar)
		var npc: String = _dir._npc_of(SID, str(ev["npc"]))
		_dq.open_dialogue_for_npc(npc) # 头上有叹号的，开口就得有这一桩
		WudangSectVerify._advance_to_choices(_dq)
		if WudangSectVerify._find_choice(_dq, str(ev["label"])) < 0:
			silent.append(ev["id"])
		_dq.close_dialogue()
		if i == 0:
			_sm.dispatch_dailies(SID)
			check.call(_dir.provide_indicator(npc) != "", "month_event_has_a_mark")
			_dq.open_dialogue_for_npc(npc)
			WudangPlayVerify._choose(str(ev["label"]))
			WudangPlayVerify._choose(str(ev["options"][0]["label"]))
			check.call(WudangSectVerify._all_pages(_dq).contains(str(ev["options"][0]["line"]).substr(0, 6)), "month_event_plays_out", str(ev["id"]))
			_dq.close_dialogue()
		else:
			_dir.month_events.pick(SID, 1)
		check.call(_dir.month_events.current(SID).is_empty(), "month_event_done_%s" % ev["id"])
	check.call(silent.is_empty(), "everyone_brings_it_up", str(silent))
	check.call(seen.size() == (_dir.content[SID]["month_events"] as Array).size(), "every_event_comes_up_in_time", "%d 桩，空 %d 个月" % [seen.size(), empty])
	check.call(str(when.get("duanwu", "")).begins_with("五月") and str(when.get("zhongqiu", "")).begins_with("八月") and str(when.get("chongyang", "")).begins_with("九月") and str(when.get("laba", "")).begins_with("腊月"), "festivals_on_time", str(when))
	var saved := _dir.export_state()
	_dir.reset_story()
	_dir.import_state(JSON.parse_string(JSON.stringify(saved)))
	check.call((_dir.get_story(SID)["events_seen"] as Array).size() == seen.size(), "month_events_saved")

	WudangPlayVerify._fresh()
	var total := int(stats["passed"]) + failures.size()
	if failures.is_empty():
		print("[WDTIME_VERIFY_PASS] All %d wudang time checks passed!" % total)
		tree.quit(0)
	else:
		print("[WDTIME_VERIFY_FAIL] %d/%d failed: %s" % [failures.size(), total, str(failures)])
		tree.quit(1)


## 实机截图：--capture-wudang-time=<png>,<view>
## point:<差事>:<地点>、event:<第几桩>、water:<第几桩>、season:<0-3>、wild:<0-3>、curtain、month:<小事 id>、page、brief
static func capture(main_node: Node, out_path: String, view: String) -> void:
	_bind(main_node)
	var tree := main_node.get_tree()
	var arg := view.split(":")
	_start()
	WudangPlayVerify._kit("outer")
	_gs.advance_day(10)
	match arg[0]:
		"point", "event", "water":
			var did := WATER if arg[0] == "water" or arg[1] == WATER else PATROL
			_give(did)
			if arg[0] != "point":
				var n := (_dir.content[SID]["dailies"][did]["scenes"] as Array).size()
				_dir.get_story(SID)["daily_seen"][did] = posmod(int(arg[1]) - int(_sm.get_state(SID)["scene_seed"]), n)
			_dir.field.start(SID, did)
			var f := _dir.field.state(SID)
			if arg[0] == "point":
				for group: Array in _dir.field.cfg(SID, did)["points"]:
					for p: Dictionary in group:
						if p["id"] == arg[2]:
							f["points"][(_dir.field.cfg(SID, did)["points"] as Array).find(group)] = arg[2]
			elif bool(_dir.daily_scene(SID, did).get("after", false)):
				f["seen"] = (f["points"] as Array).duplicate()
			_router.travel_to(WILD, "from_yard", true)
			_stand(arg[2] if arg[0] == "point" else SectFieldDuty.EVENT_ID)
			if arg.size() > 3 or arg[0] != "point" and arg.size() > 2:
				await WudangPlayVerify._frames(4)
				_dq.try_interact_nearby(true)
				_dq.speech.complete_text()
		"walk": # walk:<差事>:<地点或情景的编号>[:talk]，三件新差事用
			var wdid := arg[1]
			var dc: Dictionary = _dir.content[SID]["dailies"][wdid]
			for sc: Dictionary in dc["followups"]:
				if sc["id"] == arg[2]:
					_dir.get_story(SID)["daily_picks"][sc["follows"][0]] = [sc["follows"][1], 0]
			_sm.get_state(SID)["scene_seed"] = maxi(0, (dc["scenes"] as Array).find_custom(func(x: Dictionary) -> bool: return x["id"] == arg[2]))
			_give(wdid)
			_dir.field.start(SID, wdid)
			var is_point := false
			for group: Array in dc["field"]["points"]:
				for p: Dictionary in group:
					if p["id"] == arg[2]:
						_dir.field.state(SID)["points"][(dc["field"]["points"] as Array).find(group)] = arg[2]
						is_point = true
			var rid := str(dc["field"]["region"])
			_router.travel_to(rid, "from_yard" if rid == WILD else "from_mountain_gate", true)
			_dir.refresh_day_guide()
			_stand(arg[2] if is_point else SectFieldDuty.EVENT_ID)
			if arg.size() > 3:
				await WudangPlayVerify._frames(4)
				_dq.try_interact_nearby(true)
				_dq.speech.complete_text()
		"wall": # 丹房台基的挡土墙右端
			_router.travel_to(MT, "from_mountain_gate", true)
			_player.set_pose(Vector3(42.6, 1.8, -21.2), 3, 0)
		"rest": # 静室：静坐、闭关、读经三选一
			_router.travel_to(MT, "from_mountain_gate", true)
			(_dir.martial as MartialMeridianSystem).learn("wudang_fist")
			_player.set_pose(Vector3(52.4, 2.1, -15.6), 3, 0)
			_dir.rest_one_day(SID)
			WudangSectVerify._advance_to_choices(_dq)
			_dq.speech.complete_text()
		"seclude":
			_router.travel_to(MT, "from_mountain_gate", true)
			for art: String in ["wudang_fist", "taiyi_sword", "liuyun_sword"]:
				(_dir.martial as MartialMeridianSystem).learn(art)
			_player.set_pose(Vector3(52.4, 2.1, -15.6), 3, 0)
			_dir._seclude_menu(SID, 0)
			WudangSectVerify._advance_to_choices(_dq)
			_dq.speech.complete_text()
		"season", "wild":
			_gs.advance_day(posmod(int(arg[1]), 4) * 90) # 四月、七月、十月、正月
			_router.travel_to(MT if arg[0] == "season" else WILD, "from_mountain_gate" if arg[0] == "season" else "from_yard", true)
			if arg[0] == "season":
				_player.set_pose(Vector3(0.0, 0.05, 4.2), 3, 0)
			else:
				_player.set_pose(Vector3(0.2, 2.0, 3.4), 3, 0)
		"brief":
			_router.travel_to(MT, "from_mountain_gate", true)
			_player.set_pose(Vector3(1.2, 0.05, 5.4), 3, 0)
			_give(PATROL)
			_dq.open_dialogue_for_npc(ENFORCER)
			WudangPlayVerify._choose("巡山")
			WudangSectVerify._advance_to_choices(_dq)
			_dq.speech.complete_text()
		"month":
			for ev: Dictionary in _dir.content[SID]["month_events"]:
				if ev["id"] != arg[1]:
					(_dir.get_story(SID)["events_seen"] as Array).append(ev["id"])
				elif ev.has("when"):
					_gs.world_calendar["season_index"] = posmod(floori((int(ev["when"]) - 1) / 3.0), 4)
					_gs.world_calendar["day"] = (int(ev["when"]) - 1) % 3 * 30 + 5
				elif ev.has("season"):
					_gs.world_calendar["season_index"] = int(ev["season"])
					_gs.world_calendar["day"] = 35
			_gs.advance_day(1)
			_sm.get_state(SID)["joined_day"] = _sm.current_day - 40
			var got := _dir.month_events.current(SID)
			var npc := _dir._npc_of(SID, str(got["npc"]))
			_router.travel_to(_dq.npc_region(npc), "from_yard" if got["npc"] == "steward" else "from_mountain_gate", true)
			await WudangPlayVerify._frames(4)
			var at: Array = _dq.npcs_by_id[npc]["pos"]
			_player.set_pose(Vector3(float(at[0]) - 1.3, float(at[1]), float(at[2]) + 0.1), 2, 0)
			_dq.open_dialogue_for_npc(npc)
			WudangPlayVerify._choose(str(got["label"]))
			WudangSectVerify._advance_to_choices(_dq)
			_dq.speech.complete_text()
		"curtain":
			_router.travel_to(MT, "from_mountain_gate", true)
			var curtain := DayCurtain.new()
			main_node.add_child(curtain)
			curtain.setup(_player, _gs, Callable())
			_dir.day_curtain = curtain.play
			_dir.rest_one_day(SID, true)
			while curtain._text.modulate.a < 0.95:
				await tree.process_frame
			curtain._tween.pause()
		"page":
			_router.travel_to(MT, "from_mountain_gate", true)
			_sm.dispatch_dailies(SID)
			(main_node.get("menu_pages") as MenuPages).open("sect")
	if _dq.toast_panel != null:
		_dq.toast_panel.visible = false
	main_node.call("_on_preset_selected", 0)
	main_node.call("_snap_camera_to_preset", 0)
	await WudangPlayVerify._frames(30)
	main_node.call("_save_screenshot", out_path)
	tree.quit(0)
