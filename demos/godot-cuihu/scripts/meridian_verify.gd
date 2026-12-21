class_name MeridianVerify
extends RefCounted

## 看板 #10 自动化无头门禁：--verify-meridian
## 覆盖断言：
##  1. martial_meridians.json 配置校验（五脉/五品阶/六脉/六招/版权出处标注）
##  2. 5 种自由出身初始化（先天四维/起行城镇/行囊/自定义姓名性别/不限入派/单套精灵与装备不改外观）
##  3. 善恶 5 档边界称号与双门槛校验（entry_min_morality / join_min_morality）、5 处世立场、年历、全局 Flag
##  4. JSON + Resource (SaveSlotData) 存档读写往返一致性与清理
##  5. 武学点升重（1-10重）→ 按品阶（凡1/良2/上3/绝5/宗师8）转经脉点与严格守恒
##  6. 五脉四象环克（+12%伤 / -8%受击）、对角中立与归元免疫 + QiAuraVFX 五脉斗气映射
##  7. 1 主 3 副心法槽防重复/上限与跨脉互克耗气增加 + 副挂归元调和消除惩罚
##  8. 六脉穴位加点、BattleUnit 派生属性同步与非战斗 0 消耗无损洗点守恒
##  9. 3 槽一键流派预设保存与完整切换（心法 + 6招 + 六脉 + 斗气脉系）
## 10. BattleManager 防御保底 25% 精确公式防归零/防负与五脉战斗结算挂钩
## 11. 属性丹生涯耐受上限防线（前5颗100%、6-10颗50%、满10颗锁定、药王谷+2特权扩展）
## 12. P 键宣纸墨金成长面板开关（physical_keycode 不冲突 O/J）、同屏关键数值<=8、1280x720 零溢出、战斗中锁定洗点保护


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[MRD_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[MRD_FAIL] " + msg)
			failures.append(msg)

	var gs: GameState = main_node.game_state
	var ms: MartialMeridianSystem = main_node.martial_meridian_system
	var gp: GrowthPanelUI = main_node.growth_panel_ui
	var bm: BattleManager = main_node.battle_manager
	var player: PlayerController = main_node.player
	var qi_vfx: QiAuraVFX = main_node.qi_aura_vfx
	var hud: CuihuHUD = main_node.hud

	# ------------------------------------------------------------------ 1. Core Init & JSON Schema
	check.call(gs != null and ms != null and gp != null and GameState.instance == gs, "growth_subsystems_and_singleton_ready")
	var data_errs := ms.validate_data()
	check.call(data_errs.is_empty(), "martial_meridians_json_schema_and_copyright_notes_valid", str(data_errs))
	check.call(GameState.SINGLE_SPRITE_BASELINE and not GameState.EQUIPMENT_CHANGES_SPRITE_APPEARANCE, "phase3a_single_sprite_and_equip_no_paperdoll_contract")

	# ------------------------------------------------------------------ 2. All 5 Free Origins
	var expected_origins := {
		"wulin_heir": {"town": "江南·姑苏城", "str": 10, "cmp": 12, "con": 11, "agi": 10, "know": 1},
		"border_orphan": {"town": "关中·长安坊", "str": 12, "cmp": 10, "con": 10, "agi": 11, "know": 1},
		"poor_scholar": {"town": "中原·洛阳城", "str": 10, "cmp": 13, "con": 10, "agi": 10, "know": 2},
		"market_peddler": {"town": "中原·洛阳南市", "str": 10, "cmp": 10, "con": 11, "agi": 12, "know": 1},
		"mountain_herbalist": {"town": "巴蜀·成都西郊", "str": 11, "cmp": 10, "con": 12, "agi": 10, "know": 1},
	}
	check.call(gs.origin_order.size() == 5, "five_free_origins_registered", "count=%d" % gs.origin_order.size())
	var all_origins_ok := true
	var orig_detail := ""
	for oid in expected_origins.keys():
		var ok_apply := gs.apply_origin(oid, "测试侠客_" + oid, "female", {"strength": 1, "agility": 2})
		var od := gs.get_origin_data()
		var exp: Dictionary = expected_origins[oid]
		if not ok_apply or od == null or od.start_town_label != str(exp["town"]):
			all_origins_ok = false
			orig_detail = "town mismatch on %s" % oid
			break
		if gs.get_attr("strength") != int(exp["str"]) + 1 or gs.get_attr("comprehension") != int(exp["cmp"]) or gs.get_attr("constitution") != int(exp["con"]) or gs.get_attr("agility") != int(exp["agi"]) + 2:
			all_origins_ok = false
			orig_detail = "attr mismatch on %s: %s" % [oid, str(gs.get_all_attrs())]
			break
		if gs.knowledge_level != int(exp["know"]) or gs.origin_restricts_sect_join("wudang"):
			all_origins_ok = false
			orig_detail = "knowledge or sect lock mismatch on %s" % oid
			break
	check.call(all_origins_ok, "all_5_origins_init_attrs_town_and_unrestricted_sect", orig_detail)

	# Verify gender identity & 5-slot equipment NEVER swap 2D sprite texture
	var sprite_tex_before: Variant = player.sprite_mat.get_shader_parameter("albedo_tex")
	gs.set_character_identity("沈青霜", "female")
	for sk in GameState.EQUIPMENT_SLOT_KEYS:
		gs.equip_item(sk, "玄铁测试装_" + sk)
	var sprite_tex_after: Variant = player.sprite_mat.get_shader_parameter("albedo_tex")
	check.call(gs.character_name == "沈青霜" and gs.gender == "female" and gs.get_honorific() == "女侠" and sprite_tex_before == sprite_tex_after, "custom_name_gender_and_5slot_equip_keep_single_sprite")

	# ------------------------------------------------------------------ 3. Morality 5 Tiers, Dual Gates, 5 Stances, Calendar, Flags
	var tier_cases := [
		[150, 100, "侠名远扬"],
		[60, 60, "侠名远扬"],
		[59, 59, "正气"],
		[20, 20, "正气"],
		[19, 19, "常人"],
		[0, 0, "常人"],
		[-19, -19, "常人"],
		[-20, -20, "恶名"],
		[-59, -59, "恶名"],
		[-60, -60, "凶徒"],
		[-180, -100, "凶徒"],
	]
	var mor_ok := true
	var mor_detail := ""
	for tc in tier_cases:
		gs.set_morality(int(tc[0]))
		if gs.morality != int(tc[1]) or gs.get_morality_title() != str(tc[2]):
			mor_ok = false
			mor_detail = "in=%d got=%d/%s expect=%d/%s" % [int(tc[0]), gs.morality, gs.get_morality_title(), int(tc[1]), str(tc[2])]
			break
	check.call(mor_ok, "morality_clamp_and_5_tier_boundaries", mor_detail)

	# Dual-gate test (Wudang: entry >= -20, join >= +10, stance != weiwo)
	gs.set_morality(-10)
	gs.set_stance("zhongyong")
	var g_mid := gs.check_sect_morality_gates(-20, 10)
	check.call(bool(g_mid["can_enter"]) and not bool(g_mid["can_join"]), "dual_gate_entry_ok_join_blocked_at_minus10", str(g_mid))
	gs.set_morality(-25)
	var g_low := gs.check_sect_morality_gates(-20, 10)
	check.call(not bool(g_low["can_enter"]) and not bool(g_low["can_join"]), "dual_gate_both_blocked_at_minus25", str(g_low))
	gs.set_morality(18)
	var g_high := gs.check_sect_morality_gates(-20, 10)
	var j_ok := gs.can_join_sect(10, 100, ["weiwo"])
	gs.set_stance("weiwo")
	var j_weiwo := gs.can_join_sect(10, 100, ["weiwo"])
	check.call(bool(g_high["can_enter"]) and bool(g_high["can_join"]) and bool(j_ok["allowed"]) and not bool(j_weiwo["allowed"]), "dual_gate_join_ok_and_stance_weiwo_blocked")

	# All 5 stances + WorldCalendar + Global Flags
	var stances_ok := true
	for sid in GameState.STANCE_ORDER:
		if not gs.set_stance(sid) or gs.stance_id != sid or gs.get_stance_label() == "":
			stances_ok = false
	check.call(stances_ok and GameState.STANCE_ORDER.size() == 5, "all_5_stances_supported")
	gs.set_stance("renshan")
	gs.advance_shichen(14) # +1 day +2 shichen
	gs.advance_day(30)     # +1 season
	check.call(int(gs.world_calendar["day"]) == 2 and int(gs.world_calendar["season_index"]) == 2 and gs.get_calendar_text().contains("秋"), "world_calendar_advances_shichen_day_season", gs.get_calendar_text())
	gs.set_flag("wudang_trial_passed", true)
	gs.set_flag("luoyang_reputation", 42)
	check.call(gs.has_flag("wudang_trial_passed") and int(gs.get_flag("luoyang_reputation", 0)) == 42, "global_flags_read_write")

	# ------------------------------------------------------------------ 4. Martial Points -> Rank -> Meridian Points (1/2/3/5/8) Conservation
	ms.reset_to_starter_state(false)
	gs.knowledge_level = 3
	ms.learn_internal_art("art_quanzhen_danding", 1) # jue (5)
	ms.learn_internal_art("art_yijin_xisuijing", 1)  # zongshi (8)
	ms.add_martial_points(5000)

	var tier_test_arts := [
		["art_tuna_basic", 1],       # 凡品 +1
		["art_luohan_jingang", 2],   # 良品 +2
		["art_wudang_chunyang", 3],  # 上品 +3
		["art_quanzhen_danding", 5], # 绝品 +5
		["art_yijin_xisuijing", 8],  # 宗师 +8
	]
	var conv_ok := true
	var conv_detail := ""
	for pair in tier_test_arts:
		var aid: String = str(pair[0])
		var exp_gain: int = int(pair[1])
		var pts_before := ms.get_total_meridian_points_earned()
		var up := ms.upgrade_internal_art(aid, gs.knowledge_level)
		var pts_after := ms.get_total_meridian_points_earned()
		if not bool(up.get("ok", false)) or int(up.get("meridian_pts_gained", 0)) != exp_gain or (pts_after - pts_before) != exp_gain:
			conv_ok = false
			conv_detail = "art=%s up=%s delta=%d" % [aid, str(up), pts_after - pts_before]
			break
	check.call(conv_ok and ms.check_meridian_conservation(), "tier_conversion_1_2_3_5_8_and_conservation", conv_detail)

	# Skill upgrade to rank 10 cap check
	var sk_pts_before := ms.get_total_meridian_points_earned()
	var sk_up := ms.upgrade_skill("dragon_pierce", gs.knowledge_level) # liang (+2)
	check.call(bool(sk_up["ok"]) and ms.get_skill_rank("dragon_pierce") == 2 and (ms.get_total_meridian_points_earned() - sk_pts_before) == 2, "skill_upgrade_grants_tier_meridian_points", str(sk_up))

	# ------------------------------------------------------------------ 5. Five-Vein Ring Counter (+12% / -8%) & Guiyuan Immunity + QiAuraVFX
	var ring_pairs := [
		["jingang", "jinglei"],
		["jinglei", "xuanyin"],
		["xuanyin", "chunyang"],
		["chunyang", "jingang"],
	]
	var ring_ok := true
	for rp in ring_pairs:
		var fwd := MartialMeridianSystem.get_vein_matchup(rp[0], rp[1])
		var rev := MartialMeridianSystem.get_vein_matchup(rp[1], rp[0])
		if str(fwd["relation"]) != "advantage" or absf(float(fwd["dmg_mult"]) - 1.12) > 0.001 or absf(float(fwd["total_mult"]) - 1.12) > 0.001:
			ring_ok = false
		if str(rev["relation"]) != "disadvantage" or absf(float(rev["taken_mult"]) - 0.92) > 0.001 or absf(float(rev["total_mult"]) - 0.92) > 0.001:
			ring_ok = false
	check.call(ring_ok, "five_vein_four_element_ring_plus12_minus8")

	var diag1 := MartialMeridianSystem.get_vein_matchup("jingang", "xuanyin")
	var diag2 := MartialMeridianSystem.get_vein_matchup("jinglei", "chunyang")
	var gy_atk := MartialMeridianSystem.get_vein_matchup("guiyuan", "chunyang")
	var gy_def := MartialMeridianSystem.get_vein_matchup("jingang", "guiyuan")
	check.call(
		str(diag1["relation"]) == "neutral" and absf(float(diag1["total_mult"]) - 1.0) < 0.001
		and str(diag2["relation"]) == "neutral" and absf(float(diag2["total_mult"]) - 1.0) < 0.001
		and str(gy_atk["relation"]) == "immune" and absf(float(gy_atk["total_mult"]) - 1.0) < 0.001
		and str(gy_def["relation"]) == "immune" and absf(float(gy_def["total_mult"]) - 1.0) < 0.001,
		"diagonal_neutral_and_guiyuan_immune"
	)

	# Five-vein QiAuraVFX mapping & Layer 1 check across all 5 veins
	var vein_arts := {
		"jingang": "art_luohan_jingang",
		"jinglei": "art_taihua_yangqi",
		"xuanyin": "art_emei_shierzhuang",
		"chunyang": "art_wudang_chunyang",
		"guiyuan": "art_tuna_basic",
	}
	var vfx_all_ok := true
	var seen_rims: Array[Color] = []
	for vid in MartialMeridianSystem.VEIN_ORDER:
		ms.set_primary_internal(str(vein_arts[vid]), false)
		ms.sync_qi_aura_vfx(qi_vfx, true)
		if qi_vfx.active_vein_id != vid:
			vfx_all_ok = false
		seen_rims.append(qi_vfx.get_style_accent_color())
	var vnodes := qi_vfx.get_all_visual_nodes()
	for vn in vnodes:
		if vn.layers != WaterSystem.LAYER_ABOVE_WATER:
			vfx_all_ok = false
	check.call(vfx_all_ok and seen_rims.size() == 5 and seen_rims[0] != seen_rims[1] and seen_rims[2] != seen_rims[3] and seen_rims[3] != seen_rims[4], "five_vein_qi_aura_vfx_distinct_palettes_and_layer1")

	# ------------------------------------------------------------------ 6. 1 Primary + 3 Sub Internals & Cross-Vein Conflict vs Guiyuan Harmonization
	ms.sub_internal_ids.clear()
	ms.set_primary_internal("art_wudang_chunyang", false) # chunyang
	var dup_pri := ms.add_sub_internal("art_wudang_chunyang", false)
	check.call(not bool(dup_pri["ok"]) and str(dup_pri["reason"]) == "already_primary", "sub_slot_rejects_primary_duplicate")
	var sub1 := ms.add_sub_internal("art_emei_shierzhuang", false) # xuanyin counters chunyang -> conflict!
	var harm_conflict := ms.compute_internal_harmony()
	var d_conflict := ms.compute_derived_stats(gs)
	check.call(bool(sub1["ok"]) and str(harm_conflict["status"]) == "conflict" and float(harm_conflict["qi_cost_penalty"]) > 0.0, "cross_vein_sub_triggers_qi_cost_penalty", str(harm_conflict))

	# Slotting Guiyuan harmonizes conflict!
	var sub2 := ms.add_sub_internal("art_tuna_basic", false) # guiyuan!
	var harm_fixed := ms.compute_internal_harmony()
	var d_fixed := ms.compute_derived_stats(gs)
	check.call(bool(sub2["ok"]) and str(harm_fixed["status"]) == "harmonized" and absf(float(harm_fixed["qi_cost_penalty"])) < 0.0001 and float(d_fixed["qi_cost_mult"]) < float(d_conflict["qi_cost_mult"]), "guiyuan_sub_harmonizes_cross_vein_conflict", str(harm_fixed))

	# Max 3 sub-slots enforced
	var sub3 := ms.add_sub_internal("art_taihua_yangqi", false)
	var sub4 := ms.add_sub_internal("art_luohan_jingang", false)
	check.call(bool(sub3["ok"]) and ms.sub_internal_ids.size() == 3 and not bool(sub4["ok"]) and str(sub4["reason"]) == "sub_slots_full", "max_3_sub_internal_slots_enforced")

	# ------------------------------------------------------------------ 7. Six Meridians Allocation + Non-Combat 0-Cost Lossless Reset
	var total_pts_before_alloc := ms.get_total_meridian_points_earned()
	var base_stats := ms.compute_derived_stats(gs)
	for mid in MartialMeridianSystem.MERIDIAN_ORDER:
		var a_res := ms.allocate_meridian_node(mid, false)
		check.call(bool(a_res["ok"]), "meridian_allocate_" + mid, str(a_res))
	# Invest 4 nodes in dai (带脉) to unlock base_move +1!
	ms.allocate_meridian_node("dai", false)
	ms.allocate_meridian_node("dai", false)
	ms.allocate_meridian_node("dai", false)
	var grown_stats := ms.compute_derived_stats(gs)
	check.call(
		int(grown_stats["atk"]) > int(base_stats["atk"])
		and int(grown_stats["def_stat"]) > int(base_stats["def_stat"])
		and int(grown_stats["max_hp"]) > int(base_stats["max_hp"])
		and int(grown_stats["max_qi"]) > int(base_stats["max_qi"])
		and int(grown_stats["base_move"]) == int(base_stats["base_move"]) + 1,
		"meridians_increase_derived_battle_stats_and_dai_move_plus1",
		"atk %d->%d def %d->%d move %d->%d" % [int(base_stats["atk"]), int(grown_stats["atk"]), int(base_stats["def_stat"]), int(grown_stats["def_stat"]), int(base_stats["base_move"]), int(grown_stats["base_move"])]
	)
	check.call(ms.check_meridian_conservation() and ms.get_meridian_spent_points() > 0, "meridian_conservation_after_allocation")

	# Non-combat 0-cost lossless reset
	var silver_before_reset := gs.silver
	var reset_res := ms.reset_all_meridians(false)
	check.call(
		bool(reset_res["ok"])
		and int(reset_res["silver_cost"]) == 0
		and int(reset_res["lost_points"]) == 0
		and gs.silver == silver_before_reset
		and ms.get_meridian_spent_points() == 0
		and ms.get_available_meridian_points() == total_pts_before_alloc
		and ms.check_meridian_conservation(),
		"non_combat_lossless_zero_cost_meridian_reset",
		str(reset_res)
	)

	# ------------------------------------------------------------------ 8. 3-Slot Build Presets Save & 1-Click Switch
	# Configure Slot 0 (Chunyang + Ren 3 / Yang 2)
	ms.set_primary_internal("art_wudang_chunyang", false)
	ms.sub_internal_ids = ["art_tuna_basic"]
	ms.allocate_meridian_node("ren", false)
	ms.allocate_meridian_node("ren", false)
	ms.allocate_meridian_node("ren", false)
	ms.allocate_meridian_node("yang", false)
	ms.allocate_meridian_node("yang", false)
	ms.save_preset(0, "测试纯阳爆发")

	# Configure Slot 1 (Xuanyin + Yin 3 / Dai 2)
	ms.reset_all_meridians(false)
	ms.set_primary_internal("art_emei_shierzhuang", false)
	ms.sub_internal_ids = ["art_tuna_basic", "art_taihua_yangqi"]
	ms.allocate_meridian_node("yin", false)
	ms.allocate_meridian_node("yin", false)
	ms.allocate_meridian_node("yin", false)
	ms.allocate_meridian_node("dai", false)
	ms.allocate_meridian_node("dai", false)
	ms.save_preset(1, "测试玄阴灵动")

	# Configure Slot 2 (Jingang + Du 3 / Chong 2)
	ms.reset_all_meridians(false)
	ms.set_primary_internal("art_luohan_jingang", false)
	ms.sub_internal_ids = ["art_quanzhen_danding"]
	ms.allocate_meridian_node("du", false)
	ms.allocate_meridian_node("du", false)
	ms.allocate_meridian_node("du", false)
	ms.allocate_meridian_node("chong", false)
	ms.allocate_meridian_node("chong", false)
	ms.save_preset(2, "测试金刚铁壁")

	# Switch 2 -> 0 -> 1 -> 2 and assert full fidelity + strict conservation
	var sw0 := ms.apply_preset(0, false)
	var ok_sw0 := bool(sw0["ok"]) and ms.primary_internal_id == "art_wudang_chunyang" and ms.get_meridian_unlocked_count("ren") == 3 and ms.get_meridian_unlocked_count("yang") == 2 and ms.get_meridian_unlocked_count("du") == 0 and ms.check_meridian_conservation()
	var sw1 := ms.apply_preset(1, false)
	var ok_sw1 := bool(sw1["ok"]) and ms.primary_internal_id == "art_emei_shierzhuang" and ms.sub_internal_ids.size() == 2 and ms.get_meridian_unlocked_count("yin") == 3 and ms.get_meridian_unlocked_count("dai") == 2 and ms.check_meridian_conservation()
	var sw2 := ms.apply_preset(2, false)
	var ok_sw2 := bool(sw2["ok"]) and ms.primary_internal_id == "art_luohan_jingang" and ms.get_meridian_unlocked_count("du") == 3 and ms.get_meridian_unlocked_count("chong") == 2 and ms.check_meridian_conservation()
	check.call(ok_sw0 and ok_sw1 and ok_sw2, "three_slot_presets_full_roundtrip_and_conservation")

	# ------------------------------------------------------------------ 9. Attribute Pill Career Tolerance Cap Defense (5x100%, 5x50%, cap 10, +2 privilege)
	var str_before_pills := gs.get_attr("strength")
	var first5_ok := true
	for _i in range(5):
		var pr := gs.consume_attribute_pill("pill_strength")
		if not bool(pr["consumed"]) or int(pr["efficacy_pct"]) != 100 or int(pr["actual_gain"]) != 2:
			first5_ok = false
	var next5_ok := true
	for _i in range(5):
		var pr := gs.consume_attribute_pill("pill_strength")
		if not bool(pr["consumed"]) or int(pr["efficacy_pct"]) != 50 or int(pr["actual_gain"]) != 1:
			next5_ok = false
	var pill11_blocked := gs.consume_attribute_pill("pill_strength")
	check.call(
		first5_ok and next5_ok
		and gs.get_attr("strength") == str_before_pills + 15
		and not bool(pill11_blocked["consumed"])
		and str(pill11_blocked["reason"]) == "career_cap_reached"
		and bool(pill11_blocked["locked"]),
		"attribute_pill_tiered_decay_and_cap10_lock",
		"gain=%d pill11=%s" % [gs.get_attr("strength") - str_before_pills, str(pill11_blocked)]
	)

	# Privilege cap extension (e.g. 药王谷 +2 -> cap 12)
	gs.set_pill_cap_bonus(2)
	var p11_ext := gs.consume_attribute_pill("pill_strength")
	var p12_ext := gs.consume_attribute_pill("pill_strength")
	var p13_blocked := gs.consume_attribute_pill("pill_strength")
	check.call(
		bool(p11_ext["consumed"]) and int(p11_ext["efficacy_pct"]) == 50
		and bool(p12_ext["consumed"]) and int(p12_ext["efficacy_pct"]) == 50
		and not bool(p13_blocked["consumed"]) and str(p13_blocked["reason"]) == "career_cap_reached",
		"attribute_pill_privilege_cap_extension_plus2_then_locks"
	)

	# ------------------------------------------------------------------ 10. Save / Load Roundtrip (JSON + Resource SaveSlotData)
	var tmp_json := "user://verify_meridian_tmp_slot.json"
	var tmp_res := "user://verify_meridian_tmp_slot.tres"
	var snap_name := gs.character_name
	var snap_origin := gs.origin_id
	var snap_morality := gs.morality
	var snap_stance := gs.stance_id
	var snap_str := gs.get_attr("strength")
	var snap_mp := ms.martial_points
	var snap_pri := ms.primary_internal_id
	var snap_du := ms.get_meridian_unlocked_count("du")
	var snap_cal := gs.get_calendar_text()

	var sv_j := gs.save_to_json(tmp_json, ms, "verify_json")
	var sv_r := gs.save_to_resource(tmp_res, ms, "verify_res")
	check.call(bool(sv_j["ok"]) and bool(sv_r["ok"]), "save_json_and_resource_succeeded")

	# Mutate everything to prove load actually restores state
	gs.apply_origin("poor_scholar", "临时改名", "male")
	gs.set_morality(-80)
	gs.set_stance("panni")
	gs.set_pill_cap_bonus(0)
	gs.pill_eaten_counts.clear()
	gs.pill_attr_bonuses = {"strength": 0, "comprehension": 0, "constitution": 0, "agility": 0}
	ms.reset_to_starter_state(false)

	var ld_j := gs.load_from_json(tmp_json, ms)
	var json_rt_ok := (
		bool(ld_j["ok"])
		and gs.character_name == snap_name
		and gs.origin_id == snap_origin
		and gs.morality == snap_morality
		and gs.stance_id == snap_stance
		and gs.get_attr("strength") == snap_str
		and ms.martial_points == snap_mp
		and ms.primary_internal_id == snap_pri
		and ms.get_meridian_unlocked_count("du") == snap_du
		and gs.get_calendar_text() == snap_cal
		and gs.get_pill_career_cap() == 12
		and ms.check_meridian_conservation()
	)
	check.call(json_rt_ok, "json_save_load_roundtrip_exact")

	# Mutate again and verify Resource (.tres) SaveSlotData roundtrip
	gs.apply_origin("border_orphan", "改名二", "male")
	ms.reset_to_starter_state(false)
	var ld_r := gs.load_from_resource(tmp_res, ms)
	var res_rt_ok := (
		bool(ld_r["ok"])
		and gs.character_name == snap_name
		and gs.origin_id == snap_origin
		and gs.morality == snap_morality
		and gs.get_attr("strength") == snap_str
		and ms.primary_internal_id == snap_pri
		and ms.get_meridian_unlocked_count("du") == snap_du
		and ms.check_meridian_conservation()
	)
	check.call(res_rt_ok, "resource_save_load_roundtrip_exact")
	GameState.delete_save_file(tmp_json)
	GameState.delete_save_file(tmp_res)

	# ------------------------------------------------------------------ 11. BattleManager 25% Defense Floor & Five-Vein Combat Hooks
	var d_norm := BattleManager.compute_effective_def(100.0, 0.10, 0.0)
	var d_mix := BattleManager.compute_effective_def(100.0, 0.30, 20.0) # 70 - 20 = 50
	var d_pct_floor := BattleManager.compute_effective_def(100.0, 0.95, 0.0) # clamped to 25.0
	var d_flat_floor := BattleManager.compute_effective_def(100.0, 0.0, 999.0) # clamped to 25.0
	var d_both_floor := BattleManager.compute_effective_def(80.0, 1.50, 200.0) # clamped to 20.0
	check.call(
		absf(d_norm - 90.0) < 0.001
		and absf(d_mix - 50.0) < 0.001
		and absf(d_pct_floor - 25.0) < 0.001
		and absf(d_flat_floor - 25.0) < 0.001
		and absf(d_both_floor - 20.0) < 0.001,
		"battle_manager_effective_def_25pct_floor_formula",
		"norm=%.1f mix=%.1f pct=%.1f flat=%.1f both=%.1f" % [d_norm, d_mix, d_pct_floor, d_flat_floor, d_both_floor]
	)

	# Verify live BattleUnit & estimate_damage integration with 25% floor & 5-vein multipliers
	main_node._enter_battle_immediate(true)
	await tree.process_frame
	bm.apply_hero_growth_stats()
	var tgt := bm.dummies[0] # def_stat = 32 -> 25% floor = 8.0
	tgt.armor_shred_turns = 2
	tgt.armor_shred_pct = 0.90
	tgt.flat_armor_shred = 500.0
	var unit_eff_def := tgt.get_effective_def()
	check.call(absf(unit_eff_def - float(tgt.def_stat) * 0.25) < 0.001, "battle_unit_shred_clamps_to_25pct_floor", "base=%d eff=%.2f" % [tgt.def_stat, unit_eff_def])

	tgt.armor_shred_turns = 0
	tgt.armor_shred_pct = 0.0
	tgt.flat_armor_shred = 0.0
	bm.hero.qi_buff_turns = 0
	bm.hero.qi_vein = "jingang"
	tgt.qi_vein = "jinglei"
	var est_adv := bm.estimate_damage(bm.hero, tgt, 0, Vector2i(6, 3))
	tgt.qi_vein = "chunyang"
	var est_dis := bm.estimate_damage(bm.hero, tgt, 0, Vector2i(6, 3))
	tgt.qi_vein = "guiyuan"
	var est_gy := bm.estimate_damage(bm.hero, tgt, 0, Vector2i(6, 3))
	check.call(
		int(est_adv["damage"]) > int(est_gy["damage"])
		and int(est_gy["damage"]) > int(est_dis["damage"])
		and str((est_adv["vein"] as Dictionary)["relation"]) == "advantage"
		and str((est_dis["vein"] as Dictionary)["relation"]) == "disadvantage"
		and str((est_gy["vein"] as Dictionary)["relation"]) == "immune",
		"battle_estimate_damage_applies_five_vein_matchup",
		"adv=%d gy=%d dis=%d" % [int(est_adv["damage"]), int(est_gy["damage"]), int(est_dis["damage"])]
	)

	# ------------------------------------------------------------------ 12. In-Battle Meridian Reset & Preset Lock Protection
	var du_before_lock := ms.get_meridian_unlocked_count("du")
	var reset_in_battle := ms.reset_all_meridians(main_node.in_battle_mode)
	var preset_in_battle := ms.apply_preset(0, main_node.in_battle_mode)
	var alloc_in_battle := ms.allocate_meridian_node("ren", main_node.in_battle_mode)
	gp.set_panel_visible(true)
	gp.set_tab(1)
	await tree.process_frame
	check.call(
		not bool(reset_in_battle["ok"]) and str(reset_in_battle["reason"]) == "in_battle_locked"
		and not bool(preset_in_battle["ok"]) and str(preset_in_battle["reason"]) == "in_battle_locked"
		and not bool(alloc_in_battle["ok"]) and str(alloc_in_battle["reason"]) == "in_battle_locked"
		and ms.get_meridian_unlocked_count("du") == du_before_lock
		and gp.battle_lock_banner.visible
		and gp.reset_meridian_btn.disabled,
		"in_battle_locks_meridian_reset_alloc_and_preset_switch"
	)
	gp.set_panel_visible(false)
	main_node._exit_battle_immediate()
	await tree.process_frame

	# ------------------------------------------------------------------ 13. P-Key Panel Toggle (physical_keycode), <=8 Key Metrics & 1280x720 Zero Overflow
	var ev_p := InputEventKey.new()
	ev_p.pressed = true
	ev_p.physical_keycode = KEY_P
	var p_open_ok := gp.handle_input(ev_p)
	await tree.process_frame
	var vp_size := main_node.get_viewport().get_visible_rect().size
	var tab0_metrics := gp.get_visible_key_metric_count()
	var rect0 := gp.main_panel.get_global_rect()
	var min0 := gp.main_panel.get_combined_minimum_size()
	var top0_720 := 720.0 * gp.main_panel.anchor_top + gp.main_panel.offset_top
	var end0_720 := top0_720 + maxf(rect0.size.y, min0.y)
	var in_bounds0 := (
		rect0.position.x >= 0.0 and rect0.position.y >= 0.0
		and rect0.end.x <= vp_size.x and rect0.end.y <= vp_size.y
		and min0.x <= 980.0 and min0.y <= 558.0
		and top0_720 >= 16.0 and end0_720 <= 676.0
	)
	check.call(p_open_ok and gp.is_open and gp.overlay_bg.visible and player.controls_locked, "p_key_physical_keycode_opens_growth_panel_and_locks_player")
	check.call(tab0_metrics <= GrowthPanelUI.MAX_KEY_METRICS_PER_SCREEN and in_bounds0, "tab0_key_metrics_le8_and_1280x720_zero_overflow", "metrics=%d rect=%s min=%s y720=[%.0f,%.0f]" % [tab0_metrics, str(rect0), str(min0), top0_720, end0_720])

	gp.set_tab(1)
	await tree.process_frame
	var tab1_metrics := gp.get_visible_key_metric_count()
	var rect1 := gp.main_panel.get_global_rect()
	var min1 := gp.main_panel.get_combined_minimum_size()
	var top1_720 := 720.0 * gp.main_panel.anchor_top + gp.main_panel.offset_top
	var end1_720 := top1_720 + maxf(rect1.size.y, min1.y)
	var in_bounds1 := (
		rect1.position.x >= 0.0 and rect1.position.y >= 0.0
		and rect1.end.x <= vp_size.x and rect1.end.y <= vp_size.y
		and min1.x <= 980.0 and min1.y <= 558.0
		and top1_720 >= 16.0 and end1_720 <= 676.0
	)
	check.call(tab1_metrics <= GrowthPanelUI.MAX_KEY_METRICS_PER_SCREEN and in_bounds1 and not gp.battle_lock_banner.visible, "tab1_key_metrics_le8_and_1280x720_zero_overflow", "metrics=%d rect=%s min=%s y720=[%.0f,%.0f]" % [tab1_metrics, str(rect1), str(min1), top1_720, end1_720])

	var p_close_ok := gp.handle_input(ev_p)
	check.call(p_close_ok and not gp.is_open and not player.controls_locked, "p_key_closes_growth_panel_and_unlocks_player")

	# Non-conflict check: O & J keys pass through GrowthPanelUI when closed; bottom HUD shows P 经脉
	var ev_o := InputEventKey.new()
	ev_o.pressed = true
	ev_o.physical_keycode = KEY_O
	var ev_j := InputEventKey.new()
	ev_j.pressed = true
	ev_j.physical_keycode = KEY_J
	check.call(not gp.handle_input(ev_o) and not gp.handle_input(ev_j), "growth_panel_does_not_intercept_o_or_j_when_closed")
	check.call(hud.status_label.text.contains("P 经脉") and hud.status_label.text.contains("O 任务") and hud.status_label.text.contains("J/左键 剑招"), "hud_bottom_hint_contains_p_meridian_and_preserves_existing", hud.status_label.text)

	if failures.is_empty():
		print("[MRD_VERIFY_PASS] All %d meridian growth checks passed!" % int(stats["passed"]))
		await tree.process_frame
		tree.quit(0)
	else:
		for f in failures:
			push_error("[MRD_VERIFY_FAIL] " + f)
		print("[MRD_VERIFY_FAIL] %d failures, %d passed" % [failures.size(), int(stats["passed"])])
		await tree.process_frame
		tree.quit(1)
