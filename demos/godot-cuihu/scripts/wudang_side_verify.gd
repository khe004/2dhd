class_name WudangSideVerify
extends RefCounted

## 看板 #108 无头门禁：--verify-wudang-side
## 《没有她名字的擂台》照玩家的走法从头到尾：七月睡觉前听见剑声 → 丹房翻名册 → 跑三处 → 约师姐上屋顶 → 五个人的大典 → 真打，输赢都往下演；
## 再查：没做也不挡大典、登了册就作罢、存读档接得上、夜戏演完天会亮、大典里的呼应只在做过之后出现。

const W := preload("res://scripts/wudang_story_verify.gd")
const SID := "wudang"
const RING := "ring_name"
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
		check.call(W._said.any(func(t: String) -> bool: return t.contains("说了实话")) == win and W._said.any(func(t: String) -> bool: return t.contains("野猪，要用")) != win, "he_remembers_what_you_said_" + tag)
		var love := int(_gs.get_flag("wudang_shen_affection", 0))
		await W.end_battle(win)
		check.call(W._played.back() == ("wd_ring_won" if win else "wd_ring_lost") and side.is_done(SID, RING) and not side.night and not W._player.controls_locked and int(_gs.get_flag("wudang_shen_affection", 0)) == love + 5, "either_way_it_ends_well_" + tag, str(W._played.back()))
		check.call(side.open_steps(SID).is_empty() and side.tasks(SID).is_empty() and _dir.region_atmosphere(W.MT)["night"] == false, "over_and_daylight_" + tag)

	# 做过之后，大典三处有回应；没做过一句都没有
	for did: bool in [true, false]:
		await _member(3, 40)
		if did:
			_dir.get_story(SID)["side"][RING] = {"step": 4, "done": []}
		WudangSectVerify._old_hand(W._sm)
		W._sm.grant_renown(SID, 60)
		W._sm.try_promote(SID)
		var said := {}
		for id: String in ["wd_fireside", "wd_bout3_win", "wd_verdict"]:
			if id == "wd_bout3_win":
				_dir.start_arc(SID)
				_dir.open_arena(SID, "yield")
			elif id == "wd_verdict":
				_dir.get_story(SID).merge({"arc_stage": SectStoryDirector.ARC_VERDICT, "arena_wins": 2, "arena_bout": 3, "clues": ["spring", "furnace"]}, true)
			await W.go(str(W._cs.casts[W._cs.scenes[id]["cast"]]["region"]), "from_yard" if id == "wd_fireside" else "from_mountain_gate")
			W._said.clear()
			W._cs.play(id, "east")
			await W.settle({"wd_fireside": [], "wd_bout3_win": ["是香客", "拿下"], "wd_verdict": ["是香客", "拿下", "往左看"]}[id])
			said[id] = W._said.duplicate()
		var echo: Array = [["wd_fireside", "还没打够"], ["wd_bout3_win", "名册掉了"], ["wd_verdict", "又起风了"]]
		check.call(echo.all(func(e: Array) -> bool: return (said[e[0]] as Array).any(func(t: String) -> bool: return t.contains(e[1])) == did), "ceremony_echoes_%s" % did, str(echo.map(func(e: Array) -> int: return (said[e[0]] as Array).size())))
		check.call((said["wd_fireside"] as Array).any(func(t: String) -> bool: return t.contains("你就不想上去")) != did, "fireside_talk_changes_%s" % did)

	# 登了册，没做完的就此作罢，也不挡睡觉
	await _member(2, 5)
	_dir.get_story(SID)["arc_stage"] = SectStoryDirector.ARC_PREP
	check.call(side.open_steps(SID).is_empty() and not side.on_rest(SID, "", ""), "ceremony_closes_it")
	# 坏档
	await _member(2, 5)
	for raw: Variant in [null, [], {RING: 3}, {RING: {"step": 99}}, {RING: {"step": -4, "done": "x"}}, {RING: {"step": 2, "done": ["censer", "guest", "gong", "??"]}}, {"no_such": {"step": 1}}]:
		var got := side.import_state(SID, raw)
		_dir.get_story(SID)["side"] = got
		side.open_steps(SID)
		side.tasks(SID)
		check.call(not got.has("no_such") and (not got.has(RING) or int(got[RING]["step"]) >= 0 and int(got[RING]["step"]) <= 4 and (got[RING]["done"] as Array).size() < 3), "broken_save_is_tamed", "%s → %s" % [raw, got])
	check.call(W._bad.keys().filter(func(k: String) -> bool: return not k.begins_with("wd_roof")).is_empty(), "nobody_in_a_wall", str(W._bad))
	check.call(W._uneven.is_empty(), "talkers_are_level", str(W._uneven))
	check.call(W._missing.is_empty(), "choices_all_there", str(W._missing))
	if failures.is_empty():
		print("[WDSIDE_VERIFY_PASS] All %d side story checks passed!" % passed[0])
		tree.quit(0)
	else:
		print("[WDSIDE_VERIFY_FAIL] ", ", ".join(failures))
		tree.quit(1)


static func _member(season: int, day: int) -> void:
	await W.fresh()
	W.join()
	_gs.set_flag("wudang_morning_sparring_habit", true)
	_gs.world_calendar["year"] = int(_gs.world_calendar["year"]) + 1 # 日子只往前走
	_month(season, day)
	_dq.close_dialogue()


static func _month(season: int, day: int) -> void:
	_gs.world_calendar.merge({"season_index": season, "day": day}, true)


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
