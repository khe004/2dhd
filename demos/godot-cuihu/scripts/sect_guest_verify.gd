class_name SectGuestVerify
extends RefCounted

## 散修在武当的门禁（看板 #151）：--verify-guest
## 从山门口住下，到客卿、渡口、挑绝学，一路走真对话、真演出、真打；另查上限、存读档、改拜师

const SID := "wudang"
const YARD := "S05_wudang_mountain"

static var _main: Node
static var _tree: SceneTree
static var _dq: DialogueQuestManager
static var _gs: GameStateStore
static var _ms: MartialMeridianSystem
static var _sm: SectManager
static var _dir: SectStoryDirector
static var _cp: CutscenePlayer
static var _bm: BattleManager
static var _router: WorldRouter
static var _played: Array[String] = []


static func _bind(main_node: Node) -> void:
	_main = main_node
	_tree = main_node.get_tree()
	_dq = main_node.get("dialogue_quest_manager")
	_gs = main_node.get("game_state")
	_ms = main_node.get("martial_meridian_system")
	_sm = main_node.get("sect_manager")
	_dir = main_node.get("sect_story_director")
	_cp = main_node.get("cutscene_player")
	_bm = main_node.get("battle_manager")
	_router = main_node.get("world_router")
	WardVerify._main = _main
	WardVerify._bm = _bm
	NewbieVerify._bind(_main)


static func run(main_node: Node) -> void:
	_bind(main_node)
	await _tree.process_frame
	var failures: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[GUEST_OK] %s %s" % [label, detail])
		else:
			failures.append(label)
			push_error("[GUEST_FAIL] %s %s" % [label, detail])
	(main_node.get("save_manager") as SaveManager).autosave_enabled = false
	_cp.finished.connect(func(id: String) -> void: _played.append(id))
	_bm.use_prototype_hero_stats = false
	var errs := _dir.guest.validate() + _cp.validate_data()
	check.call(errs.is_empty(), "data_is_valid", str(errs))
	_check_gate(check)
	_check_jobs(check)
	_check_lessons(check)
	_check_caps(check)
	_check_manual(check)
	await _check_join(check)
	for branch in ["search", "guard"]:
		await _check_snow(check, branch)
		await _check_rescue(check, branch)
	await _check_ferry(check)
	_check_save(check)
	_check_balance(check)
	if failures.is_empty():
		print("[GUEST_VERIFY_PASS] All %d guest checks passed!" % passed[0])
		_tree.quit(0)
	else:
		print("[GUEST_VERIFY_FAIL] %s" % str(failures))
		_tree.quit(1)


static func _reset(visiting: bool = true) -> void:
	_cp.auto_trigger = false
	_gs.reset_to_new_game(false)
	_ms.reset_to_starter_state(false)
	_sm.reset_states()
	_dir.reset_story()
	_dq.import_state({})
	_gs.knowledge_level = 9
	_gs.set_martial_points(2000)
	_gs.equip_item("weapon", GameStateStore.PRACTICE_SWORD)
	if visiting:
		_guest()["visiting"] = true


static func _guest() -> Dictionary:
	return _dir.guest.state(SID)


## 录像用：摆到某段演出该有的进度（wudang_story_verify.gd 的 film）
static func set_stage(dir: SectStoryDirector, ms: MartialMeridianSystem, gs: GameStateStore, scene: String) -> void:
	var g := dir.guest.state(SID)
	g.merge({"visiting": true, "renown": 60}, true)
	gs.equip_item("weapon", GameStateStore.PRACTICE_SWORD)
	gs.world_calendar.merge({"season_index": 0, "day": 40}, true)
	if scene.begins_with("guest_snow"):
		dir.guest.snow = true
		dir.side.night = true
		return
	if scene == "guest_token":
		return
	g["keqing"] = true
	for art: String in ["taiyi_sword", "cotton_palm"]:
		ms.learn(art)
		ms.learned_skill_ranks[art] = 7
		g["arts"][art] = "taught"
	if scene == "guest_reunion":
		g["ferry"] = SectGuest.Ferry.PICKED


static func _make_keqing() -> void:
	_guest().merge({"renown": 60, "keqing": true}, true)


## 走一遍对话，到了选项按 picks 里的字挑；返回最后停下时的选项（连着提示）和看到的话
static func _talk(role: String, picks: Array = []) -> String:
	var seen := PackedStringArray()
	var npc := _dir._npc_of(SID, role)
	if not _dq.open_dialogue_for_npc(npc):
		return "没人应"
	return _walk(picks, seen)


static func _walk(picks: Array, seen: PackedStringArray) -> String:
	var left := picks.duplicate()
	for _i in range(40):
		if not _dq.is_dialogue_open:
			break
		seen.append(str(_dq.dialogues_by_id[_dq.active_dialogue_id]["nodes"][_dq.active_dialogue_node_id]["text"]))
		if _dq.active_dialogue_choices.is_empty():
			_dq.advance_dialogue()
			continue
		for c: Dictionary in _dq.active_dialogue_choices:
			seen.append("[%s%s]" % [c["label"], "|" + str(c["hint"]) if c.has("hint") else ""])
		if left.is_empty():
			break
		var want: String = left.pop_front()
		var at := _dq.active_dialogue_choices.find_custom(func(c: Dictionary) -> bool: return str(c["label"]).contains(want))
		if at < 0 or not _dq.select_choice(at):
			seen.append("选不了 " + want)
			break
	if _dq.is_dialogue_open:
		_dq.close_dialogue()
	return "\n".join(seen)


static func _next_month() -> void:
	_dir._pass_night(SID, "", _dir._rest_days(SID))


# ------------------------------------------------------------------ 规则

static func _check_gate(check: Callable) -> void:
	_reset(false)
	var first := _talk("gatekeeper")
	check.call(first.contains("不拜师") and _dir.check_cond("wudang:trial_open"), "gate_offers_a_bed", first)
	_talk("gatekeeper", ["不拜师"])
	check.call(_dir.guest.is_guest(SID) and not _dir.check_cond("wudang:trial_open") and _dir.check_cond("wudang:insider") and not _sm.is_member(SID) and int(_guest()["renown"]) == 0, "staying_pauses_the_trial")
	check.call(_dir.facility_prompt("S05_wudang_dorm", "disciple_dorm", "").contains("通铺") and _dir._rest_days(SID) > 1 and _dir._rest_days(SID, "disciple_dorm") == 1, "guests_can_sleep")
	check.call(_dir.day_hint(YARD).contains("2 件忙"), "guide_names_the_work", _dir.day_hint(YARD))
	_talk("gatekeeper", ["正经拜师"])
	check.call(not _dir.guest.is_guest(SID) and _dir.check_cond("wudang:trial_open"), "can_still_apply")
	# 别派出过师的人：不能再拜，只能做客
	_reset(false)
	_sm.states["tangmen"]["status"] = SectManager.STATUS_GRADUATED
	var other := _talk("gatekeeper", ["不拜师"])
	check.call(_dir.guest.is_guest(SID) and other.contains("不能再拜") and not _talk("gatekeeper").contains("正经拜师") and (_sm.check_join(SID)["reasons"] as Array).has("member_of_other_sect"), "one_master_for_life", other)
	# 善恶太低，山门不留
	_gs.set_morality(-100)
	check.call(not _dir.guest.is_guest(SID) and not _talk("gatekeeper").contains("不拜师"), "no_bed_for_villains")


static func _check_jobs(check: Callable) -> void:
	_reset()
	var day := _sm.current_day
	_talk("gatekeeper", ["守会儿山门", "拴在牌坊边"])
	var one := int(_guest()["renown"])
	check.call(one == 5 and not _talk("gatekeeper").contains("守会儿山门"), "one_job_each_a_month", str(one))
	_talk("steward", ["理药材", "倒一起晒"])
	check.call(int(_guest()["renown"]) == 6 and int(_guest()["herbs"]) == 0, "a_botched_job_barely_counts")
	check.call(_talk("senior").contains("这个月帮够了") and not bool(_dir.guest.do_job(SID, "senior", 0)["ok"]), "two_jobs_a_month")
	_next_month()
	check.call(_sm.current_day > day and _dir.guest.jobs_left(SID) == 2, "next_month_there_is_more")
	var before := _talk("gatekeeper", ["守会儿山门"])
	check.call(before.contains("信") and _gs.silver >= 0, "the_next_job_differs")
	_guest()["renown"] = 79
	_dir.guest.do_job(SID, "enforcer", 0)
	check.call(int(_guest()["renown"]) == 80, "renown_stops_at_eighty")


static func _check_lessons(check: Callable) -> void:
	_reset()
	var low := _talk("enforcer", ["请教武功"])
	check.call(low.contains("声望 0/20") and low.contains("客卿才能学") and not low.contains("请宋师兄指教"), "arts_wait_for_goodwill", low)
	_guest()["renown"] = 20
	check.call(_talk("enforcer", ["请教武功"]).contains("请宋师兄指教"), "then_you_may_challenge")
	_duel("enforcer", "wudang_spar_song", false)
	check.call(not bool(_dir.guest.learn(SID, "enforcer", "taiyi_sword")["ok"]) and int(_guest()["renown"]) == 20, "losing_teaches_nothing")
	_duel("enforcer", "wudang_spar_song", true)
	check.call(int(_guest()["renown"]) == 26 and (_guest()["wins"] as Array).has("wudang_spar_song"), "first_win_counts_once", str(_guest()["renown"]))
	_duel("enforcer", "wudang_spar_song", true)
	var mp := _gs.martial_points
	var more := _talk("enforcer", ["请教武功", "太乙剑"])
	check.call(more.contains("学哪门") and not more.contains("先跟我打") and more.contains("太乙剑。就点一下") and more.count("流云剑") >= 2, "he_asks_what_else", more)
	_talk("enforcer", ["请教武功", "流云剑"])
	check.call(int(_guest()["renown"]) == 26 and _ms.is_learned("taiyi_sword") and _ms.is_learned("liuyun_sword") and mp - _gs.martial_points == 80, "winner_learns_both", "花了 %d" % (mp - _gs.martial_points))
	check.call(_talk("steward", ["请教武功"]).contains("理药材 0/3"), "songhe_wants_help_instead")
	_guest()["herbs"] = 3
	_talk("steward", ["请教武功", "绵掌"])
	check.call(_ms.is_learned("cotton_palm") and str(_guest()["arts"]["cotton_palm"]) == "taught", "three_baskets_for_cotton_palm")
	# 剑阵、老虎
	check.call(not _talk("enforcer", ["请教武功"]).contains("摆剑阵") and not _dir.guest.can_grant(SID, "liangyi_sword"), "inner_arts_are_for_keqing")
	_dir._on_beast_beaten("houshan_tiger")
	check.call(not _ms.is_learned("tiger_claw"), "tiger_says_nothing_to_strangers")
	_guest()["renown"] = 40
	_dir._on_beast_beaten("houshan_tiger")
	check.call(_ms.is_learned("tiger_claw"), "tiger_teaches_a_friend")
	_make_keqing()
	_gs.knowledge_level = 3
	check.call(_talk("master", ["请教武功"]).contains("纯阳功") and _talk("senior", ["请教武功"]).contains("打一架"), "keqing_opens_the_rest")
	_duel("enforcer", "wudang_spar_array", true)
	check.call(not _ms.is_learned("liangyi_sword") and _talk("enforcer", ["请教武功"]).contains("学识要到 4"), "array_first_then_ask")
	_gs.knowledge_level = 4
	_talk("enforcer", ["请教武功", "两仪剑"])
	check.call(_ms.is_learned("liangyi_sword"), "then_he_explains_it")
	_gs.knowledge_level = 3
	_duel("senior", "guest_spar_shen", true)
	_talk("senior", ["请教武功", "鹤云步"])
	_gs.set_flag("cs_seen_wd_footprints", true)
	var hard := _talk("senior", ["请教武功"])
	check.call(_ms.is_learned("heyun_step") and hard.contains("学识要到 4"), "high_arts_need_learning", hard)


## 直接结算一场切磋，不进战斗；真打另外测
static func _duel(role: String, enc: String, won: bool) -> void:
	_dir._pending_duel = {"kind": "guest", "sid": SID, "encounter": enc, "npc": _dir._npc_of(SID, role)}
	_dir._finish_duel(won)


static func _check_caps(check: Callable) -> void:
	_reset()
	_guest()["arts"]["taiyi_sword"] = "taught"
	_ms.learn("taiyi_sword")
	_ms.learned_skill_ranks["taiyi_sword"] = 7
	check.call(not _ms.can_raise("taiyi_sword") and _dir.guest.cap_text("taiyi_sword").contains("客卿"), "a_guest_stops_at_seven_for_now", _dir.guest.cap_text("taiyi_sword"))
	_make_keqing()
	_ms.learn("art_wudang_chunyang")
	_ms.learned_internal_ranks["art_wudang_chunyang"] = 7
	_guest()["arts"]["art_wudang_chunyang"] = "taught"
	_dir._sync_meridian_gifts()
	var gift := _ms.bonus_meridian_points
	_guest()["ferry"] = SectGuest.Ferry.PICKED
	_dir._sync_meridian_gifts()
	check.call(_ms.bonus_meridian_points == gift + int(_ms.rules["story_points"]["insight"]), "so_does_the_chosen_art")
	_guest()["ferry"] = SectGuest.Ferry.NONE
	check.call(_ms.can_raise("art_wudang_chunyang") and gift == int(_ms.rules["story_points"]["inner"]), "keqing_gets_meridian_points", str(gift))
	check.call(_ms.can_raise("taiyi_sword") and _dir.guest.cap_of("taiyi_sword") == 10, "a_lone_keqing_has_no_ceiling")
	_sm.states["tangmen"]["status"] = SectManager.STATUS_GRADUATED
	check.call(not _ms.can_raise("taiyi_sword") and _ms.get_upgrade_cost_skill("taiyi_sword") == 0 and str(_ms.upgrade_skill("taiyi_sword")["reason"]) == "max_rank" and _dir.guest.cap_text("taiyi_sword") != "", "someone_elses_disciple_stops_at_seven")
	check.call(_dir.guest.meridian_gifts(SID, _ms.rules["story_points"]) == 0, "no_gifts_for_someone_elses_disciple")
	check.call(not _ms.can_raise("art_wudang_chunyang") and _ms.get_upgrade_cost_internal("art_wudang_chunyang") == 0, "inner_arts_stop_too")
	var pages: MenuPages = _main.get("menu_pages")
	pages.open("sect")
	var words := PackedStringArray()
	for l: Node in pages.sect_page.find_children("*", "Label", true, false):
		words.append((l as Label).text)
	pages.close()
	check.call(" ".join(words).contains("做客"), "sect_page_shows_where_you_stay", " ".join(words).left(160))
	_guest()["arts"]["taiyi_sword"] = "chosen"
	check.call(_ms.can_raise("taiyi_sword"), "the_chosen_art_goes_all_the_way")
	check.call(_dir.guest.cap_of("tongbei_fist") == 10, "jianghu_arts_are_free")


static func _check_manual(check: Callable) -> void:
	_reset()
	var item := str(_dir.guest.cfg(SID)["manual"]["item"])
	_gs.add_item(item)
	_ms.learn("cotton_palm")
	_ms.learned_skill_ranks["cotton_palm"] = 5
	_dir._check_manuals()
	check.call(_ms.is_learned("iron_palm") and _dir.guest.cap_of("iron_palm") == 4, "self_taught_stops_at_four")
	_talk("master", ["铁掌谱"])
	check.call(not _gs.inventory_items.has(item) and bool(_guest()["returned"]) and int(_guest()["renown"]) == 10, "giving_it_back_is_remembered")
	_make_keqing()
	_talk("master", ["请教武功", "震山铁掌"])
	check.call(_dir.guest.cap_of("iron_palm") == 10 and int(_ms.get_skill_rank("iron_palm")) == 1, "then_he_teaches_the_other_half")


static func _check_join(check: Callable) -> void:
	_reset()
	_make_keqing()
	_ms.learn("taiyi_sword")
	_guest()["arts"]["taiyi_sword"] = "taught"
	_talk("gatekeeper", ["正经拜师"])
	_gs.set_morality(30)
	_sm.pass_trial(SID)
	var ok := bool(_dir.try_join(SID)["ok"])
	check.call(ok and _sm.get_renown(SID) == SectGuest.JOIN_CARRY and (_guest()["arts"] as Dictionary).is_empty() and not _dir.guest.is_guest(SID) and _dir.guest.cap_of("taiyi_sword") == 10, "joining_carries_the_goodwill", "%s 声望 %d" % [ok, _sm.get_renown(SID)])
	# 铁掌谱还了、还没学，再拜师：谱子回到手里，弟子那条路还走得通
	_reset()
	var item := str(_dir.guest.cfg(SID)["manual"]["item"])
	_gs.add_item(item)
	_talk("master", ["铁掌谱"])
	check.call(not _gs.inventory_items.has(item), "manual_is_gone")
	_talk("gatekeeper", ["正经拜师"])
	_gs.set_morality(30)
	_sm.pass_trial(SID)
	_ms.learn("cotton_palm")
	_ms.learned_skill_ranks["cotton_palm"] = 5
	_dir.try_join(SID)
	await _tree.process_frame
	check.call(_sm.is_member(SID) and _gs.inventory_items.has(item) and _ms.is_learned("iron_palm"), "joining_gets_the_manual_back")


# ------------------------------------------------------------------ 剧情

## 一直演到停下来：对白自动翻，选项按 picks 里的字挑；进了战斗就按 wins 里的输赢结算
static func _run_story(picks: Array, wins: Array, limit: int = 4000) -> void:
	var idle := 0
	for _i in range(limit):
		await _tree.process_frame
		if bool(_main.get("in_battle_mode")):
			if bool(_main.call("is_battle_transition_locked")): # 墨幕还没拉完
				continue
			if wins.is_empty():
				return
			var won: bool = wins.pop_front()
			_bm.phase = BattleManager.Phase.VICTORY if won else BattleManager.Phase.DEFEAT
			_main.call("_exit_battle_immediate")
			idle = 0
			continue
		if _dq.is_dialogue_open:
			_walk(picks.filter(func(p: String) -> bool: return _dq.active_dialogue_choices.any(func(c: Dictionary) -> bool: return str(c["label"]).contains(p))), PackedStringArray())
			idle = 0
			continue
		if not _cp.is_playing:
			idle += 1
			if idle > 40 and not _router.is_transition_busy():
				return
			continue
		idle = 0
		if _cp._waiting == "choice":
			for i in range(_cp._options.size()):
				if picks.any(func(p: String) -> bool: return str(_cp._options[i]["label"]).contains(p)):
					_cp.choose(i)
					break
		else:
			_cp.skip()


## 输了喊人来救，也能走到天亮
static func _check_rescue(check: Callable, branch: String) -> void:
	_reset()
	_cp.auto_trigger = true
	_guest()["renown"] = 60
	_router.travel_to("S05_wudang_dorm", "from_yard", true)
	_dir.rest_one_day(SID, true, "disciple_dorm")
	await _run_story(["后山", "喊人"] if branch == "search" else ["守门", "你来"], [false])
	check.call(_dir.check_cond("wudang:keqing") and not _dir.guest.snow, "someone_comes_to_help_%s" % branch, str(_played))


static func _check_snow(check: Callable, branch: String) -> void:
	_reset()
	_cp.auto_trigger = true
	_guest()["renown"] = 60
	_gs.modify_stamina(-60)
	_router.travel_to("S05_wudang_dorm", "from_yard", true)
	_played.clear()
	check.call(_dir.day_hint(YARD).contains("弟子房"), "guide_says_sleep_%s" % branch)
	_dir.rest_one_day(SID, true, "disciple_dorm")
	check.call(_cp.is_playing and _cp.scene_id == "guest_snow" and _dir.region_atmosphere(YARD) == {"season": "WINTER", "night": true}, "snow_night_begins_%s" % branch, "%s %s" % [_cp.scene_id, _dir.region_atmosphere(YARD)])
	# 先输一回再打一次，再输一回就喊人
	await _run_story(["后山" if branch == "search" else "守门", "还能打", "再来", "喊人"] if branch == "search" else ["守门", "再来"], [false, true])
	var want: Array = ["guest_snow", "guest_snow_wood", "guest_snow_bit", "guest_snow_found", "guest_token"] if branch == "search" else ["guest_snow", "guest_snow_gate", "guest_snow_pushed", "guest_snow_held", "guest_token"]
	check.call(_played == want, "snow_night_plays_through_%s" % branch, str(_played))
	check.call(_dir.check_cond("wudang:keqing") and not _dir.side.night and not _dir.guest.snow and _router.current_region_id == "S05_wudang_hall" and not _dq.player.controls_locked and _gs.stamina == _gs.max_stamina, "token_in_the_morning_%s" % branch)
	# 这一夜断在半路：天亮就不下雪了
	_dir.guest.snow = true
	_dir.side._set_night(true)
	var w: Dictionary = (_main.get("save_manager") as SaveManager)._export_world()
	_dir.side._set_night(false)
	check.call(not _dir.guest.snow and str(w["season"]) != str(AtmosphereSystem.Season.WINTER), "snow_ends_with_the_night_%s" % branch, str(w["season"]))


static func _check_ferry(check: Callable) -> void:
	_reset()
	_make_keqing()
	check.call(not _dir.check_cond("wudang:guest_boat"), "boatman_waits_for_skill")
	for art: String in ["taiyi_sword", "cotton_palm"]:
		_ms.learn(art)
		_ms.learned_skill_ranks[art] = 7
		_guest()["arts"][art] = "taught"
	check.call(_dir.check_cond("wudang:guest_boat") and _dir.day_hint(YARD).contains("老艄公"), "boatman_comes")
	for how: String in ["输了让他来", "赢"]:
		_guest()["ferry"] = SectGuest.Ferry.NONE
		_router.travel_to(YARD, "from_mountain", true)
		_cp.auto_trigger = true
		_played.clear()
		_cp.play("guest_boatman")
		await _run_story(["那您来"], [how == "赢"])
		check.call(_played[-1] == "guest_boatman_won" and int(_guest()["ferry"]) == SectGuest.Ferry.MET, "boatman_story_%s" % ("won" if how == "赢" else "lost"), str(_played))
	var said := _talk("master", ["老艄公", "赐招"])
	check.call(said.contains("三十年前"), "tell_qingxu", said)
	check.call(bool(_guest()["heard"]), "he_remembers_telling")
	for _i in range(300):
		if bool(_main.get("in_battle_mode")):
			break
		await _tree.process_frame
	check.call(bool(_main.get("in_battle_mode")) and _bm.current_encounter == "guest_qingxu_five", "five_moves_start", _bm.current_encounter)
	_main.call("_exit_battle_immediate")
	_duel("master", "guest_qingxu_five", false)
	check.call(int(_guest()["ferry"]) == SectGuest.Ferry.MET, "falling_short_is_no_end")
	_duel("master", "guest_qingxu_five", true)
	check.call(int(_guest()["ferry"]) == SectGuest.Ferry.PROVED, "five_moves_taken")
	await _tree.process_frame
	_dq.close_dialogue()
	_guest()["ferry"] = SectGuest.Ferry.MET
	var again := _talk("master", ["老艄公"])
	check.call(again.contains("歇好了") and not again.contains("三十年前"), "he_tells_it_once", again)
	_guest()["ferry"] = SectGuest.Ferry.PROVED
	# 四门都看得见；学识不够的灰着
	_gs.knowledge_level = 8
	var menu := _talk("master", ["挑一门"])
	check.call(menu.contains("太极剑]") and menu.contains("太极拳]") and menu.contains("太极功]") and menu.contains("学识要到 9"), "pick_any_of_four", menu)
	# 真武荡魔剑：两门到七重，还要真打赢他
	_gs.knowledge_level = 9
	_ms.learned_skill_ranks["cotton_palm"] = 6
	check.call(_talk("master", ["挑一门"]).contains("2 门练到七重"), "grandmaster_art_needs_two")
	_ms.learned_skill_ranks["cotton_palm"] = 7
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_dir.export_state()))
	_duel("master", "guest_qingxu_full", false)
	check.call(not _ms.is_learned("zhenwu_sword"), "no_win_no_sword")
	_duel("master", "guest_qingxu_full", true)
	check.call(_ms.is_learned("zhenwu_sword") and int(_guest()["ferry"]) == SectGuest.Ferry.PICKED and _dir.guest.cap_of("zhenwu_sword") == 10, "win_then_zhenwu")
	await _tree.process_frame
	check.call(_dq.is_dialogue_open, "he_sends_you_to_the_statue")
	_dq.close_dialogue() # 没听完就走开，还能再去
	_gs.set_flag("cs_seen_guest_vigil", false)
	check.call(_talk("master").contains("坐一夜"), "vigil_can_wait")
	_played.clear()
	_router.travel_to("S05_wudang_hall", "from_yard", true)
	_cp.play("guest_vigil")
	await _run_story([], [])
	check.call(_played == ["guest_vigil"], "vigil_plays", str(_played))
	check.call(not _talk("master").contains("挑一门") and not _dir.guest._pick(SID, "taiji_sword"), "only_one_pick")
	# 挑太极剑那条
	_dir.import_state(saved)
	_talk("master", ["挑一门", "太极剑"])
	check.call(_ms.is_learned("taiji_sword") and int(_guest()["ferry"]) == SectGuest.Ferry.PICKED, "pick_taiji_sword")
	_dir._lesson_show = {}
	_router.travel_to(YARD, "from_mountain", true)
	_played.clear()
	_cp.play("guest_reunion")
	await _run_story([], [])
	check.call(_played == ["guest_reunion"], "two_old_men_eat_buns", str(_played))


static func _check_save(check: Callable) -> void:
	_reset()
	_make_keqing()
	_guest().merge({"herbs": 2, "ferry": SectGuest.Ferry.PROVED, "jobs": {"steward": 3}, "job_count": {"steward": 5}, "heard": true, "wins": ["wudang_spar_song"], "arts": {"taiyi_sword": "taught", "iron_palm": "self"}}, true)
	var was := _guest().duplicate(true)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_dir.export_state()))
	_dir.reset_story()
	_dir.import_state(saved)
	check.call(_guest() == was, "guest_survives_a_save", str(_guest()))
	(saved["story"][SID] as Dictionary).erase("guest")
	_dir.import_state(saved)
	check.call(_guest() == SectGuest.new_state(), "old_saves_start_clean")
	saved["story"][SID]["guest"] = {"renown": 999, "ferry": 9, "arts": {"nothing": "taught", "taiyi_sword": "stolen"}, "jobs": [], "wins": "x"}
	_dir.import_state(saved)
	check.call(int(_guest()["renown"]) == 80 and int(_guest()["ferry"]) == 0 and (_guest()["arts"] as Dictionary).is_empty(), "broken_saves_are_cleaned", str(_guest()))


# ------------------------------------------------------------------ 难度

## 各场用走到那儿差不多会有的本事自动打：打得过，也不是白送
static func _check_balance(check: Callable) -> void:
	_bm.set_combat_rng_override(-1.0)
	for row: Array in [["guest_snow_wolves", 4, 0.5], ["guest_snow_robbers", 4, 0.5], ["guest_spar_shen", 5, 0.4], ["guest_boat_thugs", 7, 0.6], ["guest_qingxu_five", 7, 0.5], ["guest_qingxu_full", 9, 0.3]]:
		_reset()
		(_main.get("newbie_village") as NewbieVillage).grant_basics()
		_gs.equip_item("weapon", GameStateStore.PRACTICE_SWORD)
		# 雪夜那会儿还不是客卿：只有外门三招，心法还是吐纳；后面的才有两仪剑、鹤云步和纯阳功
		var late := int(row[1]) > 4
		for art: String in ["taiyi_sword", "liuyun_sword", "liangyi_sword", "heyun_step"] if late else ["taiyi_sword", "liuyun_sword", "cotton_palm"]:
			_ms.learn(art)
			_ms.equip_skill(art)
			_ms.learned_skill_ranks[art] = row[1]
		var inner := "art_wudang_chunyang" if late else "art_tuna_basic"
		_ms.learn(inner)
		_ms.learned_internal_ranks[inner] = row[1]
		_ms.set_primary_internal(inner)
		var wins := 0
		var left := 0
		for i in range(20):
			WardVerify._enter(str(row[0]))
			_bm.phase = BattleManager.Phase.ATB_TICK
			NewbieVerify._shuffle_opening(3000 + i)
			if NewbieVerify._simulate():
				wins += 1
				left += _bm.hero.hp * 100 / _bm.hero.max_hp
			WardVerify._leave()
		check.call(wins >= int(20 * float(row[2])) and left / maxi(1, wins) <= 92, "fair_fight_%s" % row[0], "%d/20 胜，赢时剩 %d%% 气血" % [wins, left / maxi(1, wins)])
