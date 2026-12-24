class_name WudangSkillsVerify
extends RefCounted

## 武当武功门禁（任务 #89）：太极剑的范围、伤害、演出收尾，运功光柱跟着主修心法变色

static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	var bm: BattleManager = main_node.get("battle_manager")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			stats["passed"] = int(stats["passed"]) + 1
			print("[WUDANG_SKILLS_OK] %s %s" % [label, detail])
		else:
			failures.append(label)
			push_error("[WUDANG_SKILLS_FAIL] %s %s" % [label, detail])

	# 1. 平时的六个出招格不变
	check.call(bm.skills == BattleManager.SKILLS, "default_slots_unchanged")

	# 2. 主修哪一脉，运功光柱就是哪一脉的颜色；五脉互不相同
	bm.use_prototype_hero_stats = false
	bm.set_encounter("wudang_spar_array")
	var arts := {"jingang": "art_luohan_jingang", "jinglei": "art_taihua_yangqi", "xuanyin": "art_emei_shierzhuang", "guiyuan": "art_tuna_basic", "chunyang": "art_wudang_chunyang"}
	var mids: Array[Color] = []
	for vein: String in arts:
		ms.learn_internal_art(arts[vein])
		ms.set_primary_internal(arts[vein], false)
		main_node.call("_enter_battle_immediate", true)
		var mid: Color = bm._get_cinematic_palette("qi_channel")["mid"]
		if not mids.has(mid):
			mids.append(mid)
		if vein != "chunyang":
			bm.exit_battle_immediate()
			main_node.set("in_battle_mode", false)
	var gold: Color = bm._get_cinematic_palette("qi_channel")["mid"]
	check.call(mids.size() == 5, "five_vein_pillars_distinct", str(mids.size()))
	check.call(gold.r > gold.g and gold.g > gold.b * 2.0, "chunyang_pillar_warm_gold", str(gold))

	# 3. 有心法时，运功之后每一招仍是自己的颜色
	var before := bm._get_cinematic_palette("dragon_pierce")
	bm.hero.qi_buff_turns = 3
	check.call(bm._get_cinematic_palette("dragon_pierce") == before and before != bm._get_cinematic_palette("cuihu_sweep"), "skills_keep_own_color_when_buffed")
	bm.hero.qi_buff_turns = 0

	# 4. 太极剑打周身 8 格，边角不越界，不打自己
	var def: Dictionary = BattleManager.WUDANG_SKILLS["taiji_sword"]
	var slot := int(def["index"])
	bm.skills[slot] = def
	check.call(bm.compute_skill_aoe_cells(slot, Vector2i(7, 5), Vector2i(1, 0), Vector2i(7, 5)).size() == 8, "ring_has_8_cells")
	check.call(bm.compute_skill_aoe_cells(slot, Vector2i.ZERO, Vector2i(1, 0), Vector2i.ZERO).size() == 3, "ring_clipped_at_corner")
	check.call(not bm.is_skill_learned(slot), "locked_until_learned")
	ms.learned_skill_ranks["taiji_sword"] = 1

	# 5. 真打一遍：圈里的都挨打，圈外的不挨，两段伤害合起来等于预估，演完全部复原
	bm.set_simulation_frozen(true)
	bm.set_combat_rng_override(0.99)
	bm.hero.set_grid_cell(Vector2i(7, 5), true)
	bm.dummies[0].set_grid_cell(Vector2i(8, 6), true)
	bm.dummies[1].set_grid_cell(Vector2i(9, 5), true)
	bm.hero.qi = bm.hero.max_qi
	bm._begin_hero_turn()
	bm.skill_cooldowns.fill(0)
	bm.speed_mult = 2.0
	var hp0 := bm.dummies[0].hp
	var hp1 := bm.dummies[1].hp
	var est := int(bm.estimate_damage(bm.hero, bm.dummies[0], slot, bm.hero.grid_cell)["damage"])
	var dir0 := bm.hero.facing_dir
	var summary := bm.execute_hero_skill(slot, bm.hero.grid_cell)
	var layers_ok := true
	var saw_fx := false
	var t0 := Time.get_ticks_msec()
	while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
		for n: VisualInstance3D in bm.wudang_vfx.find_children("*", "VisualInstance3D", true, false):
			saw_fx = true
			if not (n is Light3D) and n.layers != WaterSystem.LAYER_ABOVE_WATER:
				layers_ok = false
		await tree.process_frame
	check.call(bool(summary["executed"]) and hp0 - bm.dummies[0].hp == est and int(summary["total_damage"]) == est, "ring_target_takes_estimated_damage", "%d / %d" % [hp0 - bm.dummies[0].hp, est])
	check.call(bm.last_skill_wave_damage_sum == bm.last_skill_expected_damage_sum, "two_stage_damage_conserved")
	check.call(bm.dummies[1].hp == hp1, "outside_ring_untouched")
	check.call(saw_fx and layers_ok, "vfx_on_layer_1")
	check.call(bm.last_skill_used_cinematic_cam and bm.last_skill_hitstop_count >= 1, "cinematic_cam_and_hitstop")
	check.call(bm.phase != BattleManager.Phase.ANIMATING and bm.hero.facing_dir == dir0, "facing_restored_after_spin")
	for i in range(240):
		if bm.wudang_vfx.get_child_count() == 0:
			break
		await tree.process_frame
	check.call(bm.wudang_vfx.get_child_count() == 0, "vfx_cleaned_up", str(bm.wudang_vfx.get_child_count()))

	if failures.is_empty():
		print("[WUDANG_SKILLS_VERIFY_PASS] All %d wudang skill checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		print("[WUDANG_SKILLS_VERIFY_FAIL] %s" % ", ".join(failures))
		tree.quit(1)
