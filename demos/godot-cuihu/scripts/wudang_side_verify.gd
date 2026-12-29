class_name WudangSideVerify
extends RefCounted

## 看板 #108 无头门禁：--verify-wudang-side
## 《没有她名字的擂台》照玩家的走法从头到尾：七月睡觉前听见剑声 → 丹房翻名册 → 跑三处 → 约师姐上屋顶 → 五个人的大典 → 真打，输赢都往下演；
## 再查：没做也不挡大典、登了册就作罢、存读档接得上、夜戏演完天会亮、大典里的呼应只在做过之后出现。

const W := preload("res://scripts/wudang_story_verify.gd")
const SID := "wudang"
const RING := "ring_name"
const HOUR := "half_hour"
const SNEAK := "sneak"
const GOD := "tea_god"
const STEPS := {RING: 4, HOUR: 3, SNEAK: 1, GOD: 3}
const WILD := "S05_wudang_wild"
const DT := 1.0 / 60.0
const ALCHEMY := "S05_wudang_alchemy"

static var _dir: SectStoryDirector
static var _gs: GameStateStore
static var _dq: DialogueQuestManager


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var failures: Array[String] = []
	var passed := [0]
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			passed[0] += 1
			print("[WDSIDE_OK] %s %s" % [label, detail])
		else:
			print("[WDSIDE_FAIL] %s FAILED %s" % [label, detail])
			failures.append(label)
	W.bind(main_node)
	W._cs.set_process(false)
	W._cs.auto_trigger = true
	_dir = W._dir
	_gs = W._gs
	_dq = W._dq
	var side := _dir.side
	check.call(_dir.validate_data().is_empty() and W._cs.validate_data().is_empty(), "data_valid", str(_dir.validate_data() + W._cs.validate_data()))

	for win: bool in [true, false]:
		var tag := "won" if win else "lost"
		# 六月：什么都没有
		await _member(1, 75)
		W._played.clear()
		check.call(side.open_steps(SID).is_empty() and not side.on_rest(SID, "", ""), "quiet_before_july_" + tag)
		# 七月：睡下之前先演夜里那段，演完还在同一觉里
		_month(2, 5)
		await W.go(W.DORM, "from_yard")
		var day := _dir._today()
		_dir.rest_one_day(SID, true)
		check.call(W._played.back() == "wd_ring_night" and side.night and W._router.current_region_id == W.MT and _dir._today() == day, "sword_in_the_night_" + tag, str(W._played))
		check.call(_nobody_else(), "plaza_is_empty_at_night_" + tag)
		await W.settle()
		for i in range(1200): # 睡一觉的天色按真实时间走
			if _dir._today() > day and not W._player.controls_locked:
				break
			await tree.process_frame
		check.call(W._played.slice(-2) == ["wd_ring_night", "wd_ring_bed"] and _dir._today() > day and not side.night and int(side.progress(SID, RING)["step"]) == 1 and W._router.current_region_id == W.DORM, "then_sleeps_till_morning_" + tag, "%s 第 %d→%d 天 夜 %s %s" % [W._played, day, _dir._today(), side.night, W._router.current_region_id])
		check.call(_dq.side_tasks().any(func(t: Dictionary) -> bool: return str(t["title"]) == "没有她名字的擂台" and str(t["step"]).contains("松鹤")), "tracker_points_to_songhe_" + tag, str(_dq.side_tasks()))
		_month(2, 40)
		check.call(str(_dir.month_events.current(SID).get("id", "")) != "zhongqiu", "mooncake_gives_way_" + tag)
		# 丹房翻名册
		await W.go(ALCHEMY, "from_yard")
		check.call(_dir.provide_indicator("npc_wudang_songhe") == "！" and await _talk("npc_wudang_songhe", ["名册还在吗"]), "ask_songhe_" + tag)
		await W.settle()
		check.call(W._played.back() == "wd_old_register" and int(side.progress(SID, RING)["step"]) == 2, "old_register_" + tag)
		# 跑三处，中途存读一回
		check.call(await _talk("npc_wudang_songhe", ["香炉", "垫块石头"]), "censer_" + tag)
		var saved: Dictionary = JSON.parse_string(JSON.stringify(_dir.export_state()))
		_dir.reset_story()
		_dir.import_state(saved)
		check.call(side.progress(SID, RING) == {"step": 2, "done": ["censer"]} and side.choices(SID, "steward").is_empty(), "errands_survive_a_save_" + tag, str(side.progress(SID, RING)))
		await W.go(W.MT, "from_mountain")
		check.call(await _talk("npc_wudang_disciple", ["有空吗", "请你当宾客"]), "guest_" + tag)
		check.call(side.choices(SID, "senior").is_empty(), "not_ready_yet_" + tag)
		check.call(await _talk("npc_wudang_song", ["借一面锣", "补一场大典" if win else "野猪"]), "gong_" + tag)
		check.call(bool(_gs.get_flag("wudang_gong_truth", false)) == win and int(side.progress(SID, RING)["step"]) == 3, "three_errands_done_" + tag, str(side.progress(SID, RING)))
		# 屋顶 → 五个人的大典 → 真打
		W._said.clear()
		check.call(await _talk("npc_wudang_shen", ["上屋顶喝酒"]), "ask_her_out_" + tag)
		await W.settle(["你也认"])
		check.call(W._played.slice(-2) == ["wd_roof", "wd_ring_open"] and W._in("wudang_ring_shen") and side.night, "roof_then_the_ring_" + tag, str(W._played.slice(-3)))
		check.call(W._said.any(func(t: String) -> bool: return t.contains("他就跟我说了")) == win and W._said.any(func(t: String) -> bool: return t.contains("野猪呢？")) != win, "he_remembers_what_you_said_" + tag)
		var love := int(_gs.get_flag("wudang_shen_affection", 0))
		await W.end_battle(win)
		check.call(W._played.back() == ("wd_ring_won" if win else "wd_ring_lost") and side.is_done(SID, RING) and not side.night and not W._player.controls_locked and int(_gs.get_flag("wudang_shen_affection", 0)) == love + 7, "either_way_it_ends_well_" + tag, str(W._played.back()))
		check.call(side.open_steps(SID).is_empty() and side.tasks(SID).is_empty() and _dir.region_atmosphere(W.MT)["night"] == false, "over_and_daylight_" + tag)

	# 做过之后，大典三处有回应；没做过一句都没有
	for did: bool in [true, false]:
		await _member(3, 40)
		if did:
			_dir.get_story(SID)["side"][RING] = {"step": 4, "done": []}
			_dir.get_story(SID)["side"][HOUR] = {"step": 3, "done": []}
		WudangSectVerify._old_hand(W._sm)
		W._sm.grant_renown(SID, 60)
		W._sm.try_promote(SID)
		var said := {}
		for id: String in ["wd_fireside", "wd_bout3_win", "wd_gate"]: # 山门一场打完，接着就是殿前断案、分栗子
			if id == "wd_bout3_win":
				_dir.start_arc(SID)
				_dir.open_arena(SID, "yield")
			elif id == "wd_gate":
				_dir.get_story(SID).merge({"arc_stage": SectStoryDirector.ARC_VERDICT, "arena_wins": 2, "arena_bout": 3, "clues": ["spring", "dregs"]}, true)
			await W.go(str(W._cs.casts[W._cs.scenes[id]["cast"]]["region"]), "from_yard" if id == "wd_fireside" else "from_mountain_gate")
			W._said.clear()
			W._cs.play(id, "east")
			await W.settle({"wd_fireside": [], "wd_bout3_win": ["是香客", "拿下"], "wd_gate": ["是香客", "拿下", "往左看"]}[id])
			said[id] = W._said.duplicate()
		var echo: Array = [["wd_fireside", "胳膊疼了三天"], ["wd_bout3_win", "那张名册"], ["wd_gate", "算我一个"], ["wd_gate", "鞋都掉了"], ["wd_gate", "越擦越红"]]
		check.call(echo.all(func(e: Array) -> bool: return (said[e[0]] as Array).any(func(t: String) -> bool: return t.contains(e[1])) == did), "ceremony_echoes_%s" % did, str(echo.map(func(e: Array) -> int: return (said[e[0]] as Array).size())))
		check.call((said["wd_fireside"] as Array).any(func(t: String) -> bool: return t.contains("你自己就不想")) != did, "fireside_talk_changes_%s" % did)

	await _half_hour(check)
	await _sneak_out(check)
	await _tea_god(check)
	await _small_shows(check)
	await _no_leftovers(check)
	await _farewell(check)
	await _called_off(check)
	await _save_mid_ceremony(check)

	# 登了册，没做完的就此作罢，也不挡睡觉
	await _member(2, 5)
	_dir.get_story(SID)["arc_stage"] = SectStoryDirector.ARC_PREP
	check.call(side.open_steps(SID).is_empty() and not side.on_rest(SID, "", ""), "ceremony_closes_it")
	# 一句没提就到了十月：照样睡进雨夜，之后不再提；十月里提完，直接说夜里去睡
	await _member(3, 10)
	_dir.get_story(SID)["side"] = _done([RING, SNEAK, GOD]).merged({HOUR: {"step": 1, "done": []}})
	_gs.set_flag("wudang_ye_message", true)
	check.call(side.choices(SID, "enforcer").size() == 1 and side.open_steps(SID).size() == 1 and str(side.open_steps(SID)[0]["step"]["id"]) == "rain", "silence_does_not_block")
	side.aside(SID, HOUR, "message")
	side.aside(SID, HOUR, "again")
	check.call(_hint().contains("后院柴门"), "then_go_to_bed", _hint())
	side.finish_step(SID, "rain")
	check.call(side.progress(SID, HOUR) == {"step": 2, "done": []} and side.choices(SID, "enforcer").is_empty(), "too_late_to_mention_it")
	check.call(side.import_state(SID, {HOUR: {"step": 1, "done": ["message", "message", "??"]}}) == {HOUR: {"step": 1, "done": ["message"]}} and side.import_state(SID, {HOUR: {"step": 2, "done": ["again"]}}) == {HOUR: {"step": 2, "done": []}}, "broken_asides_are_tamed")
	# 坏档
	await _member(2, 5)
	for raw: Variant in [null, [], {RING: 3}, {RING: {"step": 99}}, {RING: {"step": -4, "done": "x"}}, {RING: {"step": 2, "done": ["censer", "guest", "gong", "??"]}}, {"no_such": {"step": 1}}]:
		var got := side.import_state(SID, raw)
		_dir.get_story(SID)["side"] = got
		side.open_steps(SID)
		side.tasks(SID)
		check.call(not got.has("no_such") and (not got.has(RING) or int(got[RING]["step"]) >= 0 and int(got[RING]["step"]) <= 4 and (got[RING]["done"] as Array).size() < 3), "broken_save_is_tamed", "%s → %s" % [raw, got])
	check.call(W._bad.keys().filter(func(k: String) -> bool: return not k.begins_with("wd_roof") and not k.begins_with("wd_hour_room")).is_empty(), "nobody_in_a_wall", str(W._bad))
	check.call(W._uneven.is_empty(), "talkers_are_level", str(W._uneven))
	check.call(W._missing.is_empty(), "choices_all_there", str(W._missing))
	if failures.is_empty():
		print("[WDSIDE_VERIFY_PASS] All %d side story checks passed!" % passed[0])
		tree.quit(0)
	else:
		print("[WDSIDE_VERIFY_FAIL] ", ", ".join(failures))
		tree.quit(1)


## 《半个时辰》：跟踪（跟得上、太近、没站住、跟丢、半路走掉）→ 雨夜两种走法 → 送茶敲门
static func _half_hour(check: Callable) -> void:
	var tree := W._main.get_tree()
	var side := _dir.side
	for rush: bool in [true, false]:
		var tag := "rush" if rush else "wait"
		await _member(2, 40)
		check.call(not side.on_rest(SID, "", "") or W._cs.scene_id != "wd_hour_out", "nothing_before_september_" + tag)
		W._cs.abort()
		side.clear_runtime()
		_dir.get_story(SID)["side"] = _done([RING, SNEAK, GOD])
		_month(2, 65)
		W._played.clear()
		var tail := await _go_out()
		check.call(tail != null and W._router.current_region_id == WILD and side.night and not W._player.controls_locked and W._router.get_nearby_encounter(Vector3(30.7, 3.6, -8.4)).is_empty(), "you_follow_yourself_" + tag, str(W._played))
		if tail == null:
			return
		check.call(_hint().contains("跟上大师兄") and _shown().contains("跟上大师兄"), "tracker_says_follow_" + tag, _shown())
		if rush:
			var from := tail.actor.position
			# 太近：他先停下听，还不走开就回头
			W._player.position = from + Vector3(0.0, 0.0, 1.2)
			_drive(tail, 4.0, func() -> void: pass)
			check.call(tail.over and tail.retries == 0, "too_close_is_seen", "%s" % tail.mood)
			await _retry(tail)
			check.call(tail.retries == 1 and not tail.over and Vector2(tail.actor.position.x, tail.actor.position.z).distance_to(tail._xz(0)) < 0.3 and tail.gap() > tail.near_limit() and not W._player.controls_locked, "start_again_from_there", "%.1f 米" % tail.gap())
			# 不跟：跟丢
			_drive(tail, 20.0, func() -> void: pass)
			check.call(tail.over and tail.gap() > tail.far_limit(), "falling_behind_loses_him", "%.1f 米" % tail.gap())
			await _retry(tail)
			# 他回头时还在走：被看见
			_drive(tail, 20.0, func() -> void: _step_after(tail, 4.6, true))
			check.call(tail.over and tail.mood == SectTail.Mood.LOOK, "moving_while_he_looks_is_seen", "%.1f 米" % tail.gap())
			# 走掉：天亮，下回再来
			W._router.travel_to(W.MT, "from_wild", true)
			await tree.process_frame
			check.call(not side.night and side.tail == null and int(side.progress(SID, HOUR)["step"]) == 0 and _hint().contains("再跟一回") and _shown().contains("再跟一回") and not W._router.encounters_off, "walking_off_calls_it_a_night")
			_dq.close_dialogue()
			check.call(not W._player.controls_locked and _covers() == 0, "and_lets_go_of_you", "黑幕 %d" % _covers())
			tail = await _go_out()
			_mid_tail(check, tail)
		_drive(tail, 90.0, func() -> void: _step_after(tail, 4.6, false))
		check.call(tail.over and tail.retries == 0 and tail._next == tail._path.size() - 1, "a_careful_follower_makes_it_" + tag, "第 %d 点，%.1f 米" % [tail._next, tail.gap()])
		var day := _dir._today()
		await _until(func() -> bool: return W._cs.is_playing)
		await W.settle(["我替你带到"] if rush else ["自己跟他说"])
		await _until(func() -> bool: return _dir._today() > day and not W._player.controls_locked)
		check.call(W._played.slice(-2) == ["wd_hour_door", "wd_hour_bed"] and int(side.progress(SID, HOUR)["step"]) == 1 and not side.night and side.tail == null, "he_never_knocks_" + tag, str(W._played))
		check.call(not side.on_rest(SID, "", "") if int(_gs.world_calendar["season_index"]) == 2 else true, "rain_waits_for_october_" + tag)
		await _bring_him_up(check, rush)
		# 雨夜
		_month(3, 10)
		check.call(_hint().contains("后院柴门"), "tracker_says_sleep_" + tag, _hint())
		await W.go(W.DORM, "from_yard")
		_dir.rest_one_day(SID, true)
		var atmo: AtmosphereSystem = W._main.get("atmosphere_system")
		check.call(W._played.back() == "wd_hour_rain" and atmo.current_weather == AtmosphereSystem.Weather.STORM and atmo.current_season == AtmosphereSystem.Season.AUTUMN, "it_pours_" + tag)
		await W.settle(["等不了"] if rush else ["拿手令"])
		check.call(W._in("wudang_hut_wolves" if rush else "wudang_hut_wolves_few"), "wolves_" + tag, W._bm.current_encounter)
		day = _dir._today()
		await W.end_battle(rush)
		await _until(func() -> bool: return _dir._today() > day and not W._player.controls_locked)
		check.call(W._played.has("wd_hour_beaten") != rush and W._played.slice(-2) == ["wd_hour_late", "wd_hour_bed2"] and int(side.progress(SID, HOUR)["step"]) == 2, "late_either_way_" + tag, str(W._played.slice(-3)))
		check.call(not side.rain and not side.night and atmo.current_weather != AtmosphereSystem.Weather.STORM and W._said.any(func(t: String) -> bool: return t.contains("又是半个时辰")), "the_rain_stops_" + tag)
		# 送茶、敲门
		await W.go(ALCHEMY, "from_yard")
		check.call(await _talk("npc_wudang_songhe", ["大师兄去哪了"]), "ask_where_he_is_" + tag)
		await W.settle()
		check.call(W._played.slice(-2) == ["wd_hour_tea", "wd_hour_knock"] and side.is_done(SID, HOUR) and not W._player.controls_locked, "he_knocks_" + tag, str(W._played.slice(-2)))
		check.call(W._said.any(func(t: String) -> bool: return t.contains("这回你别打岔")) == rush, "message_is_remembered_" + tag)
		var door := (W._router.active_region_script_ref as Node).find_child("WW_HutDoor", true, false) as Node3D
		check.call(door != null and absf(door.rotation.y) < 0.01, "door_is_shut_again_" + tag)


## 九月跟完、还没到十月：能对宋明远提起叶从安，他把话岔开；说过就没了，中途存读也记得
static func _bring_him_up(check: Callable, promised: bool) -> void:
	var tag := "promised" if promised else "not_promised"
	_month(2, 70)
	check.call(_hint().contains("宋明远") and _hint().contains("带话") == promised, "tracker_points_to_song_" + tag, _hint())
	await W.go(W.MT, "from_mountain")
	check.call(_dir.provide_indicator("npc_wudang_song") == "！" and await _talk("npc_wudang_song", ["捎句话" if promised else "认得叶从安"]), "bring_him_up_" + tag)
	if promised:
		check.call(_hint().contains("再说一遍"), "say_it_again_hint", _hint())
		var saved: Dictionary = JSON.parse_string(JSON.stringify(_dir.export_state()))
		_dir.reset_story()
		_dir.import_state(saved)
		check.call(_dir.side.progress(SID, HOUR) == {"step": 1, "done": ["message"]}, "told_once_survives_a_save", str(_dir.side.progress(SID, HOUR)))
		check.call(await _talk("npc_wudang_song", ["还没说完"]), "say_it_again")
	check.call(not _dir.side.choices(SID, "enforcer").any(func(c: Dictionary) -> bool: return str(c["action"]).begins_with("sect:side_aside")), "he_is_not_pestered_" + tag)
	check.call(_hint().contains("十月") and int(_dir.side.progress(SID, HOUR)["step"]) == 1, "tracker_says_wait_" + tag, _hint())


## 画面右上角真正写着的
static func _shown() -> String:
	return "\n".join(_dq.tracker_side.get_children().filter(func(n: Node) -> bool: return n is Label and not n.is_queued_for_deletion()).map(func(n: Label) -> String: return n.text))


## 追踪栏里《半个时辰》那一行
static func _hint() -> String:
	for t: Dictionary in _dq.side_tasks():
		if str(t["title"]) == "半个时辰":
			return str(t["step"])
	return ""


## 跟到一半：菜单和存档都关着；直接关窗口存下来的也是平常天色
static func _mid_tail(check: Callable, tail: SectTail) -> void:
	var sv: SaveManager = W._main.get("save_manager")
	var w: Dictionary = sv.build_slot("slot_1").system_states[SaveManager.WORLD_KEY]
	check.call(tail != null and not sv.can_save() and not (W._main.get("menu_pages") as MenuPages).can_open(), "no_saving_while_you_follow")
	check.call(not bool(w["is_dusk"]) and int(w["weather"]) == AtmosphereSystem.Weather.CLEAR, "the_night_stays_out_of_saves", "%s %s" % [w["is_dusk"], w["weather"]])
	# 雨夜关窗口：季节按日子记，十月是秋天，拖到冬月是冬天
	var cal := _gs.world_calendar.duplicate(true)
	_dir.side.rain = true
	_gs.world_calendar.merge({"season_index": 3, "day": 10}, true)
	var october := int(sv.build_slot("slot_1").system_states[SaveManager.WORLD_KEY]["season"])
	_gs.world_calendar["day"] = 35
	w = sv.build_slot("slot_1").system_states[SaveManager.WORLD_KEY]
	check.call(october == AtmosphereSystem.Season.AUTUMN and int(w["season"]) == AtmosphereSystem.Season.WINTER and int(w["weather"]) == AtmosphereSystem.Weather.CLEAR, "rainy_night_saves_the_real_season", str(w["season"]))
	var here := W._router.current_region_id
	var atmo: AtmosphereSystem = W._main.get("atmosphere_system")
	W._router.current_region_id = W.DORM # 雨夜回到弟子房那几句：屋里原样存
	w = sv.build_slot("slot_1").system_states[SaveManager.WORLD_KEY]
	check.call(int(w["season"]) == atmo.current_season and int(w["weather"]) == atmo.current_weather, "indoors_keeps_its_own_light")
	W._router.current_region_id = here
	_dir.side.rain = false
	_gs.world_calendar = cal
	# 正领着夜里巡山的差事：天本来就黑；读档直接改过天色之后，重算一遍也还是黑的
	W._sm.dispatch_dailies(SID)
	(W._sm.get_state(SID)["dailies_today"] as Array).append("wd_night_patrol")
	_dir.get_story(SID)["field"] = {"did": "wd_night_patrol", "points": ["x"], "seen": [], "grade": ""}
	w = sv.build_slot("slot_1").system_states[SaveManager.WORLD_KEY]
	check.call(_dir.field.is_night(SID) and bool(w["is_dusk"]), "patrol_night_saves_as_night")
	atmo.set_dusk(false, true)
	W._router.refresh_atmosphere()
	check.call(atmo.is_dusk, "night_comes_back_after_a_load")
	_dir.get_story(SID)["field"] = {}
	(W._sm.get_state(SID)["dailies_today"] as Array).erase("wd_night_patrol")
	# 路过别的戏、差事牌、同门：都不理，只认出口
	var was := W._player.position
	W._player.position = Vector3(26.0, WildGround.walk_height(Vector2(26.0, -13.0)), -13.0)
	check.call(W._cs._is_open(W._cs.triggers.filter(func(t: Dictionary) -> bool: return str(t["scene"]) == "wd_footprints")[0]) and not W._cs.check_triggers() and not W._cs.is_playing, "no_other_scene_cuts_in")
	var points := 0
	var stray := ""
	for x in range(-32, 33):
		for z in range(-28, 13):
			W._player.position = Vector3(x, WildGround.walk_height(Vector2(x, z)), z)
			points += int(not W._router.get_nearby_region_point(W._player.position).is_empty())
			var near := _dq.get_nearest_interactable()
			if not near.is_empty() and str(near["type"]) != "portal":
				stray = str(near["id"])
	check.call(points > 0 and stray == "", "duties_wait_while_you_follow", "%d 处 %s" % [points, stray])
	W._player.position = was


static func _morning(day: int) -> bool:
	await _until(func() -> bool: return _dir._today() > day and not W._player.controls_locked)
	return _dir._today() > day and not W._player.controls_locked and not _dir.side.night and not W._router.encounters_off and W._router.current_region_id == W.DORM


static func _love(who: String) -> int:
	return int(_gs.get_flag("wudang_%s_affection" % who, 0))


## 《偷溜后山》：打赢打输都往下演；替她瞒，她记情；说实话，大师兄夜里去放药
static func _sneak_out(check: Callable) -> void:
	for win: bool in [true, false]:
		var tag := "won" if win else "lost"
		await _member(1, 5)
		_dir.get_story(SID)["side"] = _done([GOD])
		check.call(_dir.side.open_steps(SID).is_empty(), "too_soon_to_sneak_" + tag)
		_month(1, 40)
		var love := [_love("shen"), _love("song")]
		var mp := _gs.martial_points
		var paid := int((_dir.content[SID]["side_stories"] as Array).filter(func(e: Dictionary) -> bool: return str(e["id"]) == SNEAK)[0]["steps"][0]["martial_points"])
		var day := _dir._today()
		await W.go(W.DORM, "from_yard")
		W._played.clear()
		_dir.rest_one_day(SID, true)
		check.call(W._played.back() == "wd_sneak_out" and _dir.side.night and _nobody_else(), "sneaking_out_" + tag)
		await W.settle()
		check.call(W._in("wudang_sneak_tiger") and W._router.current_region_id == WILD and _dir._today() == day, "tiger_on_the_cliff_" + tag, str(W._played))
		await W.end_battle(win, ["替她瞒"] if win else ["告诉他"])
		var ok := await _morning(day)
		var tail := ["wd_sneak_won" if win else "wd_sneak_lost", "wd_sneak_cub", "wd_sneak_noodle"] + ([] if win else ["wd_sneak_medicine"]) + ["wd_sneak_bed"]
		check.call(ok and W._played.slice(-tail.size()) == tail, "home_before_dawn_" + tag, str(W._played))
		check.call([_love("shen") - love[0], _love("song") - love[1]] == ([3, 0] if win else [0, 3]) and _gs.martial_points >= mp + paid and _dir.side.is_done(SID, SNEAK), "someone_owes_you_" + tag, "%s 师姐 %d 师兄 %d" % [_gs.martial_points - mp, _love("shen") - love[0], _love("song") - love[1]])
		check.call(_dir.side.open_steps(SID).is_empty(), "only_one_such_night_" + tag)
		await W.go(WILD, "from_yard") # 平时去后山，林子里没有戏里那只老虎；山门口也没有那三个外客
		var none: bool = not W._cs.is_cast_standing("wd_sneak_wood") and not W._cs.groups.has("wd_sneak_wood")
		await W.go(W.MT, "from_mountain")
		check.call(none and not W._cs.groups.has("wd_gate"), "nobody_left_behind_" + tag)


## 《山神送茶》：问三个人 → 夜里蹲静室 → 第二天在山门怎么说；之后自己被罚面壁，门口也有茶
static func _tea_god(check: Callable) -> void:
	for keep: bool in [true, false]:
		var tag := "keep" if keep else "tell"
		await _member(1, 75)
		_dir.get_story(SID)["side"] = _done([SNEAK])
		check.call(not _dir.side.on_rest(SID, "", ""), "nobody_to_wait_for_yet_" + tag)
		await W.go(ALCHEMY, "from_yard")
		check.call(await _talk("npc_wudang_songhe", ["你也被罚过面壁", "踮着脚"]), "songhe_saw_him_" + tag)
		await W.go(W.MT, "from_mountain")
		check.call(await _talk("npc_wudang_disciple", ["静室真的闹山神", "两丈"]) and await _talk("npc_wudang_shen", ["你信有山神吗", "蹲他一回"]), "everyone_has_a_story_" + tag)
		check.call(int(_dir.side.progress(SID, GOD)["step"]) == 1, "tonight_then_" + tag)
		var day := _dir._today()
		await W.go(W.DORM, "from_yard")
		W._played.clear()
		_dir.rest_one_day(SID, true)
		check.call(W._played.back() == "wd_god_watch" and _dir.side.night, "waiting_outside_" + tag)
		await W.settle()
		check.call(await _morning(day) and W._played.slice(-2) == ["wd_god_watch", "wd_god_bed"] and int(_dir.side.progress(SID, GOD)["step"]) == 2, "it_was_him_" + tag, str(W._played))
		await W.go(W.MT, "from_mountain")
		var love := _love("song")
		check.call(await _talk("npc_wudang_disciple", ["还在说山神"]), "gate_gossip_" + tag)
		await W.settle(["三丈高"] if keep else ["山神姓宋"])
		check.call(W._played.back() == "wd_god_tell" and _dir.side.is_done(SID, GOD) and _love("song") - love == (3 if keep else 0) and not W._player.controls_locked and not W._router.encounters_off, "how_you_put_it_" + tag, str(_love("song") - love))
		# 自己被罚
		for confined: bool in [true, false]:
			W._sm.get_state(SID)["confined_until"] = _dir._today() + 20 if confined else 0
			day = _dir._today()
			await W.go(W.MT, "from_dorm")
			W._played.clear()
			W._said.clear()
			_dir.rest_one_day(SID, true)
			await W.settle()
			await _until(func() -> bool: return _dir._today() > day and not W._player.controls_locked)
			check.call(W._played.has("wd_god_mine") == confined and _dir._today() > day and not _dir.side.night and not W._player.controls_locked, "tea_when_confined_%s_%s" % [tag, confined], str(W._played))


## 师姐的五段小演出：两种选法都演得完，好处照选的给，只给一次
static func _small_shows(check: Callable) -> void:
	var all: Array = _dir.content[SID]["month_events"]
	var shows := {"melon": [1, "我一个人吃的", "留了一块"], "copy": [2, "替她抄", "磨墨"], "snow_sword": [3, "拔剑", "数步子"], "kite": [0, "踩着肩膀", "长竿"], "tassel": [2, "赌就赌", "送她"]}
	for id: String in shows:
		var ev: Dictionary = all.filter(func(e: Dictionary) -> bool: return str(e["id"]) == id)[0]
		for i in [0, 1]:
			await _member(int(shows[id][0]), 40)
			_dir.get_story(SID)["events_seen"] = all.map(func(e: Dictionary) -> String: return str(e["id"])).filter(func(s: String) -> bool: return s != id)
			await W.go(W.MT, "from_mountain")
			var opt: Dictionary = ev["options"][i]
			var had := [_gs.martial_points, W._sm.get_renown(SID)]
			W._played.clear()
			var asked := await _talk("npc_wudang_shen", [str(ev["label"])])
			await W.settle([shows[id][i + 1]])
			var got := [_gs.martial_points - had[0], W._sm.get_renown(SID) - had[1]]
			check.call(asked and W._played == [str(ev["scene"])] and got == [int(opt.get("martial_points", 0)), int(opt.get("renown", 0))], "show_%s_%d" % [id, i], "%s %s 问到 %s 本月 %s" % [W._played, got, asked, _dir.month_events.current(SID).get("id", "")])
			_dir.handle_action("sect:event_done:%s:%d" % [SID, i])
			check.call([_gs.martial_points - had[0], W._sm.get_renown(SID) - had[1]] == got and _dir.month_events.current(SID).is_empty() and not W._player.controls_locked and not W._cs.is_playing, "once_only_%s_%d" % [id, i])


## 关着自动开演：小事照旧用对话，人留在原地；演到一半跳过，道具、绳子、灯、脚印都收干净；同一夜两条支线都能开，只演一条
static func _no_leftovers(check: Callable) -> void:
	var all: Array = _dir.content[SID]["month_events"]
	await _member(2, 40)
	_dir.get_story(SID)["events_seen"] = all.map(func(e: Dictionary) -> String: return str(e["id"])).filter(func(s: String) -> bool: return s != "copy")
	await W.go(W.MT, "from_mountain")
	W._cs.auto_trigger = false
	W._played.clear()
	var ev: Dictionary = all.filter(func(e: Dictionary) -> bool: return str(e["id"]) == "copy")[0]
	var mp := _gs.martial_points + int(ev["options"][0]["martial_points"])
	var told := await _talk("npc_wudang_shen", ["在抄书", "替她抄"])
	W._cs.auto_trigger = true
	check.call(told and W._played.is_empty() and W._router.current_region_id == W.MT and _gs.martial_points == mp and _dir.month_events.current(SID).is_empty(), "talk_still_works_without_a_show")

	W._skip = true
	for id: String in ["wd_sneak_herb", "wd_god_watch", "wd_melon", "wd_snow_walk", "wd_kite", "wd_tassel", "wd_god_mine"]:
		await _member(2, 40)
		await W.go(str(W._cs.casts[W._cs.scenes[id]["cast"]]["region"]), "from_yard" if id == "wd_sneak_herb" else "from_mountain")
		W._cs.abort()
		W._cs.play(id)
		var most := 0
		for i in range(4000): # 演到东西都摆出来，再跳过
			W._cs.tick(DT)
			most = maxi(most, W._cs.stage.get_child_count() + _held())
			if W._cs._waiting == "say":
				W._cs.advance()
			elif W._cs._waiting == "choice":
				W._cs.choose(0)
				most = 0 # 选完再看一回
			elif most > 0 and i > 240:
				break
		var asks: bool = (W._cs.scenes[id]["steps"] as Array).any(func(s: Dictionary) -> bool: return str(s["do"]) == "choice")
		check.call(W._cs.is_playing and W._cs.scene_id == id, "still_on_stage_" + id)
		W._cs.skip()
		if asks and W._cs._waiting == "choice":
			W._cs.choose(0)
			W._cs.skip()
		if id == "wd_sneak_herb":
			W._cs.abort()
		await W.settle()
		if bool(W._main.get("in_battle_mode")):
			W._main.call("_exit_battle_immediate")
		check.call(most > 0 and W._cs.stage.get_child_count() == 0 and W._cs.stage._items.is_empty() and W._cs.stage._ropes.is_empty() and W._cs.stage._walkers.is_empty() and _held() == 0, "skipping_cleans_up_" + id, "最多 %d 件，剩 %d" % [most, W._cs.stage.get_child_count() + _held()])
	# 火光和压暗正亮着的时候跳过：一场跳到收场，一场跳进战斗
	for id: String in ["wd_ring_won", "wd_hour_wolves"]:
		await _member(2, 40)
		await W.go(str(W._cs.casts[W._cs.scenes[id]["cast"]]["region"]), "from_yard" if id == "wd_hour_wolves" else "from_mountain")
		W._cs.abort()
		W._cs.play(id)
		var lit := 0
		for i in range(2000):
			W._cs.tick(DT)
			lit = maxi(lit, W._cs.fx.fx_count())
			if W._cs._waiting == "say":
				W._cs.advance()
			elif lit > 0 and i > 240:
				break
		var mid := W._cs.is_playing and W._cs.scene_id == id
		W._cs.skip()
		await W.settle()
		var fight := bool(W._main.get("in_battle_mode"))
		var dim := (W._main.get("atmosphere_system") as AtmosphereSystem).get_cinematic_dim()
		check.call(mid and lit > 0 and W._cs.fx.fx_count() == 0 and dim < 0.001 and not W._cs.is_playing and fight == (id == "wd_hour_wolves") and (fight or not W._player.controls_locked), "skipping_puts_out_the_lights_" + id, "最多 %d 件，剩 %d，压暗 %.2f，中途 %s 战 %s 演 %s 锁 %s" % [lit, W._cs.fx.fx_count(), dim, mid, fight, W._cs.is_playing, W._player.controls_locked])
		if fight:
			W._main.call("_exit_battle_immediate")
	W._skip = false

	# 飞过去的东西这一帧就从原处起；半路收起来也不报错
	await _member(2, 40)
	await W.go(W.MT, "from_mountain")
	W._cs.play("wd_tassel")
	W._cs._item({"id": "t", "art": "tassel", "at": [0.0, 3.4], "y": 1.0})
	var at := W._cs.stage.item("t").global_position
	W._cs._item({"id": "t", "at": [2.0, 3.4], "y": 1.0, "time": 0.4, "async": true})
	check.call(W._cs.stage.item("t").global_position.is_equal_approx(at), "it_starts_where_it_was")
	W._cs.tick(DT)
	W._cs._item({"id": "t", "off": true})
	W._cs._item({"id": "t2", "art": "tassel", "at": [0.0, 3.4], "y": 1.0})
	W._cs._item({"id": "t2", "at": [2.0, 3.4], "y": 1.0, "time": 0.4, "async": true})
	W._cs._item({"id": "t2", "off": true})
	W._cs._item({"id": "t2", "art": "tassel", "at": [1.0, 3.4], "y": 1.0})
	var again := W._cs.stage.item("t2").global_position
	for i in range(40):
		W._cs.tick(DT)
	check.call(W._cs.stage.item("t") == null and W._cs.stage.item("t2").global_position.is_equal_approx(again), "dropped_in_flight")
	W._cs.abort()

	await _member(2, 5)
	_dir.get_story(SID)["side"] = _done([GOD])
	for want: String in ["wd_sneak_bed", "wd_ring_bed"]:
		var day := _dir._today()
		await W.go(W.DORM, "from_yard")
		W._played.clear()
		_dir.rest_one_day(SID, true)
		await W.settle()
		if W._in("wudang_sneak_tiger"):
			await W.end_battle(true, ["替她瞒"])
		check.call(await _morning(day) and W._played.back() == want and W._played.has("wd_ring_night") == (want == "wd_ring_bed"), "one_story_a_night_" + want, str(W._played))


static func _held() -> int:
	return W._main.find_children("Item_*", "Sprite3D", true, false).size()


## 出师下山：两条支线都做过，她才把青云剑穗系在你剑上
static func _farewell(check: Callable) -> void:
	for ids: Array in [[RING, SNEAK], [RING], [SNEAK]]:
		await _member(3, 60)
		_dir.get_story(SID)["side"] = _done(ids)
		await W.go(str(W._cs.casts[W._cs.scenes["wd_farewell_road"]["cast"]]["region"]), "from_mountain")
		W._cs.abort()
		W._cs.play("wd_farewell_road")
		await W.settle()
		check.call(bool(_gs.get_flag("wudang_qingyun_tassel", false)) == (ids.size() == 2) and not W._player.controls_locked, "tassel_at_parting_%s" % "_".join(ids))


## 黑幕刚盖上、人还没摆好就读档或重来：排着队的那次不许再开始
static func _called_off(check: Callable) -> void:
	await _member(2, 40)
	_dir.get_story(SID)["side"] = _done([RING, SNEAK, GOD])
	_month(2, 65)
	_dir.side.night = true
	_dir.side.begin_tail(SID, "follow")
	check.call(_covers() == 1, "cover_goes_up_first")
	_dir.side.clear_runtime()
	for i in range(5):
		await W._main.get_tree().process_frame
	check.call(_dir.side.tail == null and _covers() == 0 and not _dir.side.night and W._router.current_region_id != WILD, "called_off_before_it_starts", "黑幕 %d" % _covers())
	# 夜戏没人接着演：自己天亮
	_dir.side._set_night(true)
	_dir.side.watch(9.0)
	check.call(_dir.side.night, "one_slow_frame_is_not_enough")
	for i in range(13):
		_dir.side.watch(0.1)
	_dir.side.stay()
	for i in range(13):
		_dir.side.watch(0.1)
	check.call(_dir.side.night, "night_waits_while_busy")
	for i in range(4):
		_dir.side.watch(0.1)
	check.call(not _dir.side.night and not W._router.encounters_off, "orphaned_night_ends")


## 大典打完一场存档，读回来接着打：场次、气血、破绽都在
static func _save_mid_ceremony(check: Callable) -> void:
	var sv: SaveManager = W._main.get("save_manager")
	sv.save_dir = "user://wd_side_verify_%d" % OS.get_process_id()
	for half: bool in [false, true]:
		var tag := "second_half" if half else "bout_two"
		await _member(3, 40)
		WudangSectVerify._old_hand(W._sm)
		W._sm.grant_renown(SID, 60)
		W._sm.try_promote(SID)
		_dir.start_arc(SID)
		_dir.open_arena(SID, "yield")
		W._cs.abort()
		_dir.get_story(SID).merge({"arena_bout": 2 if half else 1, "arena_wins": 1, "arena_hp": 55.0, "arena_half": half, "arena_edge": true}, true)
		await W.go(W.MT, "from_mountain_gate")
		W._cs.abort()
		_dq.close_dialogue()
		check.call(sv.save_slot("slot_1"), "saves_between_bouts_" + tag)
		await W.fresh()
		check.call(int(_dir.get_story(SID)["arena_bout"]) == 0 and sv.load_slot("slot_1", true) == "ok", "loads_between_bouts_" + tag)
		var st := _dir.get_story(SID)
		check.call(int(st["arc_stage"]) == SectStoryDirector.ARC_ARENA and is_equal_approx(float(st["arena_hp"]), 55.0) and bool(st["arena_half"]) == half and bool(st["arena_edge"]), "nothing_is_lost_" + tag, str(st["arena_hp"]))
		W._played.clear()
		_dir.interact_facility(W.MT, "taiji_courtyard")
		await W.settle()
		var enc := "wudang_arena_heipao_frost" if half else "wudang_arena_shuangdao"
		var foe: BattleUnit = W._bm.dummies[0] if not W._bm.dummies.is_empty() else null
		var full := float(EnemyAI.get_encounter(enc)["units"][0]["hp"])
		var want := full * float(_dir._arena_cfg(SID)["advice_hp_scale"]) * (float(_dir._arena_cfg(SID).get("stance_hp_scale", 1.0)) if _dir._stance_bonus(SID) == "arena" else 1.0)
		check.call(W._in(enc) and foe != null and absf(float(foe.max_hp) - want) <= 2.0, "fight_goes_on_" + tag, "%s 对手 %s / %.0f" % [W._played, foe.max_hp if foe != null else -1, want])
		check.call(absf(100.0 * W._bm.hero.hp / W._bm.hero.max_hp - 55.0) <= 1.0, "still_as_tired_" + tag, "%d / %d" % [W._bm.hero.hp, W._bm.hero.max_hp])
		W._main.call("_exit_battle_immediate")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sv.slot_path("slot_1")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sv.save_dir))


static func _covers() -> int:
	return W._main.find_children("TailCover*", "CanvasLayer", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion() and not n.get_parent().is_queued_for_deletion()).size()


static func _until(done: Callable) -> void:
	for i in range(1800):
		if done.call():
			return
		await W._main.get_tree().process_frame


## 睡觉前跟出去，直到能自己走
static func _go_out() -> SectTail:
	await W.go(W.DORM, "from_yard")
	_dir.rest_one_day(SID, true)
	await W.settle()
	await _until(func() -> bool: return _dir.side.tail != null)
	if _dir.side.tail != null:
		_dir.side.tail.set_physics_process(false)
	return _dir.side.tail


static func _drive(tail: SectTail, sec: float, move: Callable) -> void:
	for i in range(int(sec / DT)):
		if tail.over:
			return
		move.call()
		tail.tick(DT)


static func _retry(tail: SectTail) -> void:
	await _until(func() -> bool: return not tail.over)


## 照玩家的走路速度跟着，离 keep 米就不再靠近；careful 的人他一停就站住
static func _step_after(tail: SectTail, keep: float, careless: bool) -> void:
	if tail.mood in [SectTail.Mood.ALERT, SectTail.Mood.LOOK] and not careless:
		return
	var p := W._player.position
	var to := tail.actor.position - p
	to.y = 0.0
	if to.length() > keep or careless and tail.mood == SectTail.Mood.LOOK:
		p += to.normalized() * W._player.move_speed * DT
		W._player.position = Vector3(p.x, WildGround.walk_height(Vector2(p.x, p.z)), p.z)


static func _member(season: int, day: int) -> void:
	await W.fresh()
	W.join()
	_gs.set_flag("wudang_morning_sparring_habit", true)
	_gs.world_calendar["year"] = int(_gs.world_calendar["year"]) + 1 # 日子只往前走
	_month(season, day)
	_dir.get_story(SID)["side"] = _done([SNEAK, GOD]) # 两条轻的另外单独查
	_dq.close_dialogue()


static func _done(ids: Array) -> Dictionary:
	var out := {}
	for id: String in ids:
		out[id] = {"step": STEPS[id], "done": []}
	return out


static func _month(season: int, day: int) -> void:
	_gs.world_calendar.merge({"season_index": season, "day": day}, true)
	W._sm.sync_day_to_calendar()


## 找人说话，照着选；选不到返回 false
static func _talk(npc: String, wants: Array) -> bool:
	_dq.open_dialogue_for_npc(npc)
	for w: String in wants:
		var i := WudangSectVerify._find_choice(_dq, w)
		if i < 0:
			_dq.close_dialogue()
			return false
		WudangSectVerify._pick(_dq, i)
		await W._main.get_tree().process_frame
	_dq.close_dialogue()
	return true


## 演夜戏时，场上除了演员没有别人
static func _nobody_else() -> bool:
	return not _dq.active_npc_entries.any(func(e: Dictionary) -> bool: return (e["node"] as Node3D).visible) \
		and not W._main.get_tree().get_nodes_in_group("idle_figures").any(func(n: Node) -> bool: return (n as Node3D).visible)
