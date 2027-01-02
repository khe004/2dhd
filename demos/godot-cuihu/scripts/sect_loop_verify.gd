class_name SectLoopVerify
extends RefCounted

## 看板 #11 无头门禁：--verify-sect-loop
## 用 data/sects.json 里的两个门派各跑一遍完整门派闭环，证明框架是数据驱动的：
## 双门槛 → 拜师考核 → 拜师 → 日常派发与结算 → 门规受罚 / 逐出 → 晋升 → 兴衰分歧 → 出师 / 叛师 / 赎罪 → 存档往返。

static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[SECT_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[SECT_FAIL] " + msg)
			failures.append(msg)

	# ---------- 1. 主场景接入与数据
	var live: SectManager = main_node.get("sect_manager")
	check.call(live != null and live.is_inside_tree(), "main_scene_has_sect_manager")
	check.call(live != null and live.sect_order.size() >= 2, "main_sect_manager_loaded", str(live.sect_order if live else []))

	var sm := _fresh()
	var errs := sm.validate_data()
	check.call(errs.is_empty(), "sects_json_valid", str(errs))
	check.call(sm.renown_tiers.size() == 5, "five_renown_tiers")
	check.call(sm.get_renown_cap("wudang") == 80, "neutral_cap_80")

	# 框架代码里不能出现具体门派
	var hard := []
	var src_ok := true
	for f in FRAMEWORK_SCRIPTS:
		var src := FileAccess.get_file_as_string(f)
		src_ok = src_ok and src.length() > 0
		for sid in sm.sect_order:
			var s := sm.get_sect(sid)
			if src.contains('"%s"' % sid) or src.contains(s.display_name):
				hard.append("%s:%s" % [f.get_file(), sid])
	check.call(src_ok and hard.is_empty(), "no_hardcoded_sect_in_5_framework_scripts", str(hard))

	# 数据校验能抓住常见配置错误
	var bad := _raw_data()
	var bw: Dictionary = bad["sects"][0]
	bw["gates"]["allowed_genders"] = []
	bw["gates"]["entry_max_morality"] = -50
	bw["dailies"]["slots_per_month"] = 0
	bw["arc"]["min_renown"] = 95
	bw["rules"][0]["penalty"]["suspend"] = ["no_such_privilege"]
	bw["dailies"]["pool"][1]["id"] = bw["dailies"]["pool"][0]["id"]
	var sm_bad := SectManager.new()
	sm_bad.load_from_dict(bad)
	var bad_errs := sm_bad.validate_data()
	sm_bad.free()
	var expect_keys := ["上下限颠倒", "allowed_genders", "daily_slots_per_month", "剧情触发", "未定义的特权", "重复"]
	var missing := []
	for k in expect_keys:
		if not str(bad_errs).contains(k):
			missing.append(k)
	check.call(missing.is_empty(), "validate_catches_bad_config", "missing=%s" % str(missing))

	# 门槛的性别与善恶上限（用改过的数据，不影响正式配置）
	var gdata := _raw_data()
	gdata["sects"][1]["gates"]["allowed_genders"] = ["female"]
	gdata["sects"][1]["gates"]["entry_max_morality"] = 10
	gdata["sects"][1]["gates"]["join_max_morality"] = -10
	var sm_g2 := SectManager.new()
	sm_g2.load_from_dict(gdata)
	var pg := SectPlayerProfile.new()
	sm_g2.bind_player(pg)
	pg.morality = 0
	var rg: Array = sm_g2.check_join("tangmen")["reasons"]
	check.call(rg.has("gender_restricted") and rg.has("join_morality"), "gender_and_join_max_gate", str(rg))
	pg.morality = 30
	check.call(sm_g2.can_enter("tangmen")["reason"] == "entry_morality", "entry_max_gate")
	sm_g2.free()

	# ---------- 2. 拜师双门槛
	var p := SectPlayerProfile.new()
	sm.bind_player(p)
	p.morality = -30
	check.call(not sm.can_enter("wudang")["ok"], "entry_gate_blocks_low_morality")
	check.call(sm.can_enter("tangmen")["ok"], "entry_gate_differs_per_sect", "tangmen entry -60")
	p.morality = 0
	check.call(sm.can_enter("wudang")["ok"] and (sm.check_join("wudang")["reasons"] as Array).has("join_morality"), "join_gate_stricter_than_entry")
	p.morality = 15
	p.stance_id = "weiwo"
	check.call((sm.check_join("wudang")["reasons"] as Array).has("stance_forbidden"), "stance_gate")
	p.stance_id = "gangzheng"
	var jr: Array = sm.check_join("wudang")["reasons"]
	check.call(jr.size() == 1 and jr.has("trial_not_passed"), "trial_required_before_join", str(jr))
	check.call(sm.pass_trial("wudang") and sm.join_sect("wudang")["ok"], "join_after_trial")
	check.call(sm.get_rank("wudang") == "outer" and sm.get_renown("wudang") == 20, "join_starts_outer_renown20")
	check.call(bool(p.get_flag("sect_wudang_member")), "member_flag_written_to_player")
	sm.pass_trial("tangmen")
	check.call((sm.check_join("tangmen")["reasons"] as Array).has("member_of_other_sect"), "one_active_sect_at_a_time")
	check.call(sm.change_master("wudang", "elder_b") and sm.is_member("wudang"), "change_master_is_not_betrayal")

	# ---------- 3. 声望档位
	check.call(sm.is_privilege_available("wudang", "shop_basic") and not sm.is_privilege_available("wudang", "arts_grade_superior"), "tier20_unlocks_only_tier20")
	check.call(sm.is_privilege_available("wudang", "alchemy_room") and not sm.is_privilege_available("wudang", "advanced_teach"), "sect_privileges_follow_tiers")

	# ---------- 4. 日常派发
	var today := sm.dispatch_dailies("wudang")
	check.call(today.size() == 3, "dispatch_three_offers", str(today))
	check.call(sm.dispatch_dailies("wudang") == today, "dispatch_deterministic_same_day")
	sm.set_day(30)
	check.call(sm.dispatch_dailies("wudang") == today, "one_dispatch_covers_the_whole_month")
	var outer_never_inner := true
	var combos := {}
	for month in range(30):
		sm.set_day(month * 30 + 1)
		var ids := sm.dispatch_dailies("wudang")
		combos[",".join(ids)] = true
		if ids.has("wd_jingxiang_errand"):
			outer_never_inner = false
	check.call(outer_never_inner, "rank_gated_daily_not_dispatched_to_outer")
	sm.set_day(301)
	sm.get_state("wudang")["joined_day"] = 301
	today = sm.dispatch_dailies("wudang")
	var r1 := sm.complete_daily("wudang", today[0])
	check.call(r1["ok"] and sm.get_renown("wudang") > 20, "daily_raises_renown", str(r1))
	check.call(p.silver + p.martial_points > 0, "daily_public_rewards_go_to_player_state", "silver=%d mp=%d" % [p.silver, p.martial_points])
	check.call(not sm.complete_daily("wudang", today[0])["ok"], "daily_not_repeatable_same_day")
	check.call(not sm.complete_daily("wudang", "wd_jingxiang_errand")["ok"], "undispatched_daily_rejected")

	# ---------- 5. 门规受罚
	var ren_before := sm.get_renown("wudang")
	var pun := sm.report_deed("bully_weak")
	check.call(pun.size() == 1 and sm.get_renown("wudang") == maxi(0, ren_before - 10), "rule_penalty_renown", str(pun))
	check.call(sm.is_suspended("wudang", "alchemy_room") and sm.is_confined("wudang"), "rule_suspends_and_confines")
	check.call(not sm.is_privilege_available("wudang", "alchemy_room"), "suspended_privilege_unavailable")
	check.call(sm.complete_daily("wudang", today[1])["reason"] == "confined", "confined_blocks_dailies")
	check.call(sm.is_member("wudang") and sm.report_deed("unrelated_deed").is_empty(), "unrelated_deed_no_penalty")
	sm.advance_day(30)
	check.call(not sm.is_confined("wudang") and sm.is_suspended("wudang", "alchemy_room"), "confinement_ends_before_suspension")
	sm.advance_day(30)
	check.call(not sm.is_suspended("wudang", "alchemy_room") and not sm.is_confined("wudang"), "suspension_expires")
	if sm.get_renown("wudang") < 20:
		sm.grant_renown("wudang", 20 - sm.get_renown("wudang"))
	check.call(sm.is_privilege_available("wudang", "alchemy_room"), "privilege_restored_after_expiry", "renown=%d" % sm.get_renown("wudang"))

	# ---------- 6. 积累 → 晋升 → 中性上限
	_grind(sm, "wudang", 40)
	check.call(sm.get_renown("wudang") <= 80, "neutral_cap_respected", str(sm.get_renown("wudang")))
	check.call(sm.try_promote("wudang") and sm.get_rank("wudang") == "inner", "promote_to_inner")
	var saw_inner_daily := false
	for i in 20:
		sm.advance_day(30)
		if sm.dispatch_dailies("wudang").has("wd_jingxiang_errand"):
			saw_inner_daily = true
	check.call(saw_inner_daily, "inner_rank_unlocks_inner_daily")
	_grind(sm, "wudang", 40)
	check.call(sm.try_promote("wudang") and sm.get_rank("wudang") == "true_disciple", "promote_to_true_disciple")
	check.call(sm.get_renown("wudang") == 80 and sm.is_privilege_available("wudang", "arts_grade_peerless") and not sm.is_privilege_available("wudang", "grandmaster_transmission"), "tier80_reached_tier100_locked_before_arc")
	check.call(sm.can_trigger_arc("wudang")["ok"], "arc_available")
	check.call(not sm.check_graduation("wudang")["ok"], "graduation_needs_arc")

	# ---------- 7. 存档往返后分叉：衰落线 / 昌盛线
	var snap := JSON.parse_string(JSON.stringify(sm.export_state())) as Dictionary
	var sm_d := _fresh()
	var p_d := SectPlayerProfile.new()
	p_d.morality = 15
	sm_d.bind_player(p_d)
	check.call(sm_d.import_state(snap) and sm_d.get_renown("wudang") == 80 and sm_d.get_rank("wudang") == "true_disciple", "save_load_roundtrip_json")

	check.call(sm_d.resolve_arc("wudang", "decline") and sm_d.get_renown("wudang") == 60 and sm_d.get_renown_cap("wudang") == 60, "decline_locks_cap_60")
	check.call(not sm_d.is_privilege_available("wudang", "arts_grade_peerless") and bool(p_d.get_flag("xiangyang_bandit_rate_up")), "decline_seals_tier80_and_sets_flags")
	sm_d.grant_renown("wudang", 30)
	check.call(sm_d.get_renown("wudang") == 60, "decline_cap_holds_after_gain")
	check.call(not sm_d.graduate("wudang", false)["ok"], "graduation_exam_fail")
	check.call(sm_d.graduate("wudang", true)["ok"] and sm_d.get_state("wudang")["status"] == "graduated", "decline_line_can_graduate")
	check.call(sm_d.is_privilege_available("wudang", "shop_basic"), "graduate_keeps_privileges")
	sm_d.pass_trial("tangmen")
	check.call((sm_d.join_sect("tangmen")["reasons"] as Array).has("member_of_other_sect"), "graduate_keeps_one_master")

	check.call(sm.resolve_arc("wudang", "prosper") and sm.get_renown_cap("wudang") == 100, "prosper_unlocks_cap_100")
	var gained := sm.grant_renown("wudang", 4)
	check.call(is_equal_approx(gained, 5.0), "prosper_gain_mult_125", str(gained))
	_grind(sm, "wudang", 20)
	check.call(sm.get_renown("wudang") == 100 and sm.is_privilege_available("wudang", "grandmaster_transmission"), "prosper_reaches_tier100")
	check.call(not sm.resolve_arc("wudang", "decline"), "arc_resolves_once")
	sm.report_deed("bully_weak")
	check.call(sm.check_graduation("wudang")["reason"] == "confined", "no_graduation_while_confined")

	# 脏存档：类型错、越界、未知枚举都被钳制；结构错则拒绝且不动当前状态
	var sm_s := _fresh()
	var dirty := {"schema_version": 1, "current_day": -5, "states": {"wudang": {
		"status": "hacked", "support": 999, "fortune": "invalid", "arc_resolved": true,
		"dailies_today": ["deleted_daily", "wd_alchemy_watch"], "dispatch_day": 3.0, "offense_counts": {"ghost_rule": 9}}}}
	var imported := sm_s.import_state(dirty)
	var ds := sm_s.get_state("wudang")
	check.call(imported and ds["status"] == "none" and ds["fortune"] == "neutral" and not ds["arc_resolved"] and sm_s.get_renown("wudang") == 80 and sm_s.current_day == 1 and ds["dailies_today"] == ["wd_alchemy_watch"] and (ds["offense_counts"] as Dictionary).is_empty(), "dirty_save_sanitized", str(ds))
	sm_s.import_state(snap)
	var before_bad := sm_s.get_renown("wudang")
	check.call(not sm_s.import_state({"schema_version": 1, "states": {"wudang": "garbage"}}) and sm_s.get_renown("wudang") == before_bad, "malformed_save_rejected_atomically")
	sm_s.free()

	# ---------- 8. 屡犯逐出
	var sm_e := _fresh()
	var p_e := SectPlayerProfile.new()
	p_e.morality = 20
	sm_e.bind_player(p_e)
	sm_e.pass_trial("wudang")
	sm_e.join_sect("wudang")
	sm_e.report_deed("accept_assassin_contract")
	check.call(sm_e.is_member("wudang"), "first_offense_not_expelled")
	var res_e := sm_e.report_deed("accept_assassin_contract")
	check.call(res_e.size() == 1 and res_e[0]["outcome"] == "expelled" and sm_e.get_state("wudang")["affinity"] <= -40, "repeat_offense_expels")
	check.call((sm_e.check_join("wudang")["reasons"] as Array).has("expelled_from_this_sect"), "expelled_cannot_rejoin")

	# ---------- 9. 死律叛门、追杀与赎罪（另一个门派，同一套代码）
	var sm_b := _fresh()
	var p_b := SectPlayerProfile.new()
	p_b.morality = -50
	p_b.stance_id = "weiwo"
	sm_b.bind_player(p_b)
	check.call(not sm_b.can_enter("wudang")["ok"] and sm_b.pass_trial("tangmen") and sm_b.join_sect("tangmen")["ok"], "evil_player_joins_tolerant_sect")
	check.call(sm_b.get_rank("tangmen") == "outer" and sm_b.dispatch_dailies("tangmen").size() == 2, "second_sect_runs_same_loop")
	var res_b := sm_b.report_deed("leak_sect_blueprint")
	var st_b := sm_b.get_state("tangmen")
	check.call(res_b.size() == 1 and res_b[0]["outcome"] == "betrayed", "death_rule_triggers_betrayal")
	check.call(sm_b.get_renown("tangmen") == 0 and st_b["affinity"] == -80 and st_b["hunted"], "betrayal_zero_renown_hostile_hunted")
	check.call(not sm_b.can_enter("tangmen")["ok"] and bool(p_b.get_flag("sect_tangmen_hunting")), "hunted_blocks_entry")
	check.call(sm_b.atone("tangmen", "pay_silver")["reason"] == "not_enough_silver", "atonement_needs_silver")
	check.call(sm_b.atone("tangmen", "forfeit_art")["reason"] == "forfeit_art_required" and sm_b.get_state("tangmen")["hunted"], "forfeit_atonement_needs_art_id")
	p_b.silver = 6000
	check.call(sm_b.atone("tangmen", "pay_silver")["ok"] and p_b.silver == 1000 and not sm_b.get_state("tangmen")["hunted"], "atonement_stops_hunt")
	check.call((sm_b.check_join("tangmen")["reasons"] as Array).has("betrayed_this_sect"), "betrayed_cannot_rejoin")

	# ---------- 10. 私投他派 = 叛师
	var sm_f := _fresh()
	var p_f := SectPlayerProfile.new()
	p_f.morality = 20
	sm_f.bind_player(p_f)
	sm_f.pass_trial("wudang")
	sm_f.join_sect("wudang")
	check.call(sm_f.defect_to("no_such_sect")["reasons"] == ["unknown_sect"] and sm_f.is_member("wudang"), "defect_to_unknown_keeps_membership")
	var df_fail := sm_f.defect_to("tangmen")
	check.call(not df_fail["ok"] and (df_fail["reasons"] as Array).has("trial_not_passed") and sm_f.is_member("wudang") and not sm_f.get_state("wudang")["hunted"], "defect_precheck_failure_keeps_membership", str(df_fail))
	sm_f.pass_trial("tangmen")
	var df := sm_f.defect_to("tangmen")
	check.call(df["ok"] and sm_f.get_state("wudang")["status"] == "betrayed" and sm_f.is_member("tangmen"), "defect_betrays_old_sect", str(df))

	# ---------- 11. 与 #10 GameState / MartialMeridianSystem 对接
	var root_gs := main_node.get_node_or_null("/root/GameState")
	var live_martial: Node = main_node.get("martial_meridian_system")
	check.call(live != null and root_gs != null and live.player_state == root_gs and live.martial_sink == live_martial, "main_binds_root_gamestate_and_martial_system")
	var gs := GameStateStore.new()
	var sm_g := _fresh()
	sm_g.bind_player(gs, live_martial)
	check.call(sm_g.current_day == SectManager.calendar_to_day(gs.world_calendar), "day_follows_gamestate_calendar", str(sm_g.current_day))
	gs.morality = 15
	gs.stance_id = "gangzheng"
	var silver0 := gs.silver
	var mp0 := gs.martial_points
	sm_g.pass_trial("wudang")
	var ok_join: bool = sm_g.join_sect("wudang")["ok"]
	check.call(ok_join and bool(gs.get_flag("sect_wudang_member", false)), "gamestate_gate_and_flags")
	var silver_due := 0
	var mp_due := 0
	sm_g.dispatch_dailies("wudang")
	sm_g.get_state("wudang")["dailies_today"] = ["wd_alchemy_watch", "wd_morning_drill"] # 一件给钱、一件不给
	for id: String in ["wd_alchemy_watch", "wd_morning_drill"]:
		var rw: Dictionary = sm_g.complete_daily("wudang", id).get("rewards", {})
		silver_due += int(rw.get("silver", 0))
		mp_due += int(rw.get("martial_points", 0))
	check.call(silver_due > 0 and gs.silver == silver0 + silver_due, "gamestate_receives_silver_once", "%d -> %d (+%d)" % [silver0, gs.silver, silver_due])
	check.call(mp_due > 0 and gs.martial_points == mp0 + mp_due, "gamestate_receives_martial_points_once", "%d -> %d (+%d)" % [mp0, gs.martial_points, mp_due])
	sm_g.report_deed("bully_weak")
	var day0 := sm_g.current_day
	gs.advance_day(60)
	check.call(sm_g.current_day == day0 + 60 and not sm_g.is_suspended("wudang", "alchemy_room"), "calendar_advance_expires_suspension", "%d -> %d" % [day0, sm_g.current_day])
	sm_g.betray("wudang", "test")
	check.call(sm_g.atone("wudang", "forfeit_art", "no_such_art")["reason"] == "art_not_learned" and sm_g.get_state("wudang")["hunted"], "forfeit_requires_learned_art")
	sm_g.free()
	gs.free()

	for m in [sm, sm_d, sm_e, sm_b, sm_f]:
		m.free()

	var total := int(stats["passed"]) + failures.size()
	if failures.is_empty():
		print("[SECT_VERIFY_PASS] All %d sect loop checks passed!" % total)
		tree.quit(0)
	else:
		print("[SECT_VERIFY_FAIL] %d/%d failed" % [failures.size(), total])
		tree.quit(1)


const FRAMEWORK_SCRIPTS: Array[String] = [
	"res://scripts/sect_manager.gd",
	"res://scripts/sect_player_profile.gd",
	"res://scripts/resources/sect_data.gd",
	"res://scripts/resources/sect_rule_data.gd",
	"res://scripts/resources/sect_daily_data.gd",
]


static func _raw_data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(SectManager.DATA_PATH))


static func _fresh() -> SectManager:
	var m := SectManager.new()
	m.load_data()
	return m


## 每月把派到的日常全部做完，连做 months 个月
static func _grind(m: SectManager, sect_id: String, months: int) -> void:
	for i in months:
		m.advance_day(30)
		for id in m.dispatch_dailies(sect_id):
			m.complete_daily(sect_id, id)
